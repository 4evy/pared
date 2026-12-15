import AssetBridge
import Foundation

func checkService(catalog: Catalog) -> ExitStatus {
  guard paredAssetRuntimeIsAvailable() else {
    report("Cannot load UnifiedAssetFramework")
    return .unavailable
  }
  do {
    for name in catalog.assetTypes.keys {
      try catalog.modelAsset(name).validateConfiguration()
    }
  } catch {
    report(String(describing: error))
    return .unavailable
  }
  guard modelServiceAvailable() else { return .unavailable }
  report("Reached reset handler with a nonexistent set; no real assets selected")
  return .success
}

// Matching local interfaces don't prove service access. Probe before
// cancelling subscriptions or sending any real model requests
func modelServiceAvailable() -> Bool {
  let reply = Reply<Bool>()
  guard
    let service = ParedOperationService(errorHandler: { error in
      let failure = error as NSError
      reply.finish(
        false,
        message:
          "Cannot reach Apple’s model service (\(failure.domain) \(failure.code)). "
          + "No model changes requested.")
    })
  else {
    report("Required private XPC interface is unavailable; no model changes requested")
    return false
  }
  defer { service.invalidate() }
  var sendError: NSError?
  let sent = paredPerformReset(
    service, [UnifiedAssets.checkTarget],
    { error in
      let error = error as NSError?
      let missing = error?.userInfo[UnifiedAssets.checkTarget] as? NSError
      let reachedHandler =
        error?.domain == UnifiedAssets.errorDomain
        && error?.code == UnifiedAssets.missingConfigurationCode
        && missing?.localizedFailureReason == UnifiedAssets.missingConfigurationReason
      reply.finish(
        reachedHandler,
        message: reachedHandler
          ? nil
          : "Unexpected model service reply; no model changes requested: \(String(describing: error))"
      )
    }, &sendError)
  guard sent else {
    report("Cannot send model service check: \(String(describing: sendError))")
    return false
  }
  guard let available = reply.wait(timeout: UnifiedAssets.replyTimeout) else {
    report("Model service check timed out; no model changes requested")
    return false
  }
  return available
}

func resetModels(_ targets: [String], catalog: Catalog) -> ExitStatus {
  guard !targets.isEmpty else {
    report("No asset sets selected; no request sent")
    return .success
  }
  guard paredAssetRuntimeIsAvailable() else {
    report("Cannot load UnifiedAssetFramework")
    return .unavailable
  }
  let assets: [ModelAssetSet]
  do {
    assets = try catalog.modelAssets(targets)
    for asset in assets { try asset.validateConfiguration() }
  } catch {
    report(String(describing: error))
    return .unavailable
  }
  guard modelServiceAvailable() else { return .unavailable }
  let broker = ModelBrokerInventory()
  // Warn before cancelling subscriptions or requesting removal, since the
  // reset reply cannot substitute for an unreadable payload inventory
  var pending: [ModelAssetSet] = []
  for asset in assets {
    do {
      if try modelPayloadDirectories(assetType: asset.assetType, broker: broker).isEmpty {
        report("\(catalog.modelTitle(asset.name)): no model folders to remove")
        continue
      }
    } catch {
      let reason =
        modelInventoryAccessDenied(error)
        ? "macOS denied access to the model folder"
        : error.localizedDescription
      report(
        "\(catalog.modelTitle(asset.name)): \(reason). Proceeding without a pre-removal folder check. An accepted request won't confirm deletion."
      )
    }
    pending.append(asset)
  }
  // Cancel Pared's subscriptions for the selected sets so they do not request
  // the models again; leave subscriptions owned by Apple or other apps alone
  let selected = Set(targets)
  let requests = catalog.features.values.compactMap { feature -> String? in
    guard let recovery = feature.recovery, recovery.subscriber == UnifiedAssets.subscriber,
      !selected.isDisjoint(with: feature.assetSets)
    else { return nil }
    return recovery.name
  }
  let cancelled = unsubscribeModelRequests(requests, subscriber: UnifiedAssets.subscriber)
  guard cancelled == .success else { return cancelled }
  // Isolate set-specific failures, but stop immediately on transport errors
  // or timeouts. Never replay a request with an unknown outcome
  let resetStarted = Date()
  var failed = false
  for asset in pending {
    let title = catalog.modelTitle(asset.name)
    let result = modelOperation(.reset(assetSet: asset.name)) { error, reply in
      if let error {
        let reason = removalHasLocks(error)
          ? "macOS reported locks. Close apps using these models if folders remain."
          : "\(error.localizedDescription) (\(error.domain) \(error.code))"
        reply.finish(.failure, message: "\(title): \(reason)")
      } else {
        reply.finish(.success, message: "\(title): macOS accepted the removal request")
      }
    }
    switch result {
    case .success: break
    case .failure: failed = true
    default: return result
    }
  }
  let inventory = verifyModelRemoval(assets, catalog: catalog)
  // Reset can retain its initial lock error after forced removal succeeds
  // A readable, empty inventory establishes the requested outcome anyway
  if inventory == .success { return .success }
  if inventory == .verificationUnavailable, !pending.isEmpty {
    let types = Set(assets.lazy.map(\.assetType))
    let evidence = modelEliminationEvidence(since: resetStarted, assetTypes: types)
    if evidence.assetTypes == types {
      report(ModelEliminationEvidence.confirmation)
      report(
        "The daemon reported no remaining matching payload descriptors or locked payloads. Pared couldn't verify folders or measure reclaimed space."
      )
      return .verificationUnavailable
    }
  }
  return failed ? .failure : inventory
}

func removalHasLocks(_ error: NSError, depth: Int = 0) -> Bool {
  guard depth < 8 else { return false }
  if let usage = error.userInfo["currentLockUsage"] as? NSDictionary, usage.count > 0 {
    return true
  }
  if error.localizedFailureReason == "Could not eliminate as there are current locks" {
    return true
  }
  return error.userInfo.values.contains {
    guard let nested = $0 as? NSError else { return false }
    return removalHasLocks(nested, depth: depth + 1)
  }
}

private enum ModelRemovalObservation: Hashable {
  case removed, remaining, unavailable, accessDenied
}

func verifyModelRemoval(
  _ assets: [ModelAssetSet], catalog: Catalog, root: URL = UnifiedAssets.assetDirectory
) -> ExitStatus {
  let broker = ModelBrokerInventory()
  let observations = Set(
    assets.map { asset -> ModelRemovalObservation in
      let title = catalog.modelTitle(asset.name)
      do {
        let paths = try modelPayloadDirectories(
          assetType: asset.assetType, root: root, broker: broker)
        guard !paths.isEmpty else { return .removed }
        report("\(title): \(paths.count) model folder(s) remain; removal is incomplete")
        return .remaining
      } catch {
        if modelInventoryAccessDenied(error) {
          report(
            "\(title): macOS denied access to the model folder; removal could not be checked")
          return .accessDenied
        }
        report("\(title): removal could not be checked: \(error.localizedDescription)")
        return .unavailable
      }
    })
  let remaining = observations.contains(.remaining)
  let accessDenied = observations.contains(.accessDenied)
  let unreadable = !observations.isDisjoint(with: [.unavailable, .accessDenied])
  if !remaining && !unreadable {
    report("No model folders remain for the selected sets; reclaimed disk space was not measured")
  }
  if accessDenied {
    report("Access errors don't prove models are in use or removal failed.")
    report(
      "Check System Settings > Privacy & Security > Full Disk Access for this Pared build or terminal app. Reopen it and run 'pared models status' without repeating removal. Protected folders may require Apple entitlements that neither sudo nor Full Disk Access grants."
    )
  }
  if remaining {
    report(
      "macOS may still be removing or using models. Run 'pared models status'. If folders remain, check MobileAsset deletion logs for locks before closing apps or restarting."
    )
  } else if unreadable {
    report("Removal is unverified; Pared could not inspect every selected model folder.")
  }
  if remaining { return .failure }
  return unreadable ? .verificationUnavailable : .success
}

func modelOperation(
  _ operation: ModelOperation,
  completion handler: @escaping @Sendable (NSError?, Reply<ExitStatus>) -> Void
) -> ExitStatus {
  // Apple's interface supplies the oneway method signature and allowed object
  // classes; a plain Swift protocol produces an incompatible XPC message
  // Asset removal runs in the daemon; calling UAFAutoAssetManager's removal
  // helpers directly as a non-root process can return nil without removing
  let reply = Reply<ExitStatus>()
  guard
    let service = ParedOperationService(errorHandler: { error in
      reply.finish(
        .outcomeUnknown, message: "XPC transport error; request outcome may be unknown: \(error)")
    })
  else {
    report("Required private XPC interface is unavailable")
    return .unavailable
  }
  defer { service.invalidate() }
  do {
    try operation.send(to: service) { handler($0 as NSError?, reply) }
  } catch {
    report("Cannot send model request: \(error)")
    return .unavailable
  }
  return reply.wait()
}
