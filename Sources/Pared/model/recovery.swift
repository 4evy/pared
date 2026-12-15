import AssetBridge
import Foundation

func recoverModels(
  _ names: [String], policy: Policy, catalog: Catalog, dryRun: Bool
) throws -> ExitStatus {
  guard !names.isEmpty else { throw CLIError("models download requires feature names") }
  let downloads = try names.map { name -> ModelDownload in
    guard policy.state(name) == .enabled else {
      throw CLIError("Enable \(name) in the selected policy before downloading")
    }
    let feature = catalog.features[name]!
    guard let recovery = feature.recovery else {
      throw CLIError(
        "No download subscription for \(name). Enable it in its Apple app.")
    }
    if let minimum = recovery.minimumOSMajorVersion,
      ProcessInfo.processInfo.operatingSystemVersion.majorVersion < minimum
    {
      throw CLIError("Recovery for \(name) requires macOS \(minimum) or newer")
    }
    return try ModelDownload(recovery, feature: feature)
  }
  let batches = try ModelSubscriptionBatch.prepare(downloads)
  let targets = Set(downloads.lazy.flatMap(\.native.resolvedAssetSets))
  let assets = try catalog.modelAssets(targets.sorted(), includingDownloadDependencies: true)
  do {
    for asset in assets { try asset.validateConfiguration() }
  } catch {
    report(String(describing: error))
    return .unavailable
  }
  if dryRun {
    FileHandle.standardOutput.write(try jsonData(downloads.map(\.preview)))
    return .success
  }
  try validateDownloadPreferences(policy: policy, catalog: catalog, names: names)
  // Other AI profiles can still block downloads after Pared's is replaced
  let managedURL = URL(fileURLWithPath: "/Library/Managed Preferences/com.apple.MobileAsset.plist")
  if FileManager.default.fileExists(atPath: managedURL.path) {
    guard
      let managed = try PropertyListSerialization.propertyList(
        from: Data(contentsOf: managedURL), format: nil) as? [String: Any]
    else { throw CLIError("Installed download policy has an unknown format; no request sent") }
    for asset in assets {
      let key = "DownloadServerBaseURLOverride-\(asset.assetType)"
      switch managed[key] as? String {
      case "https://127.0.0.1:9/pared-blocked/":
        throw CLIError("An older Pared profile blocks model downloads. Replace or remove it.")
      case "https://127.0.0.1:9/", "https://updates.cdn-apple.com/removemacai-blocked/":
        throw CLIError(
          "A profile blocks \(asset.name) downloads. Check for a RemoveMacAI profile in System Settings.")
      default: break
      }
    }
  }
  guard modelServiceAvailable() else { return .unavailable }
  for batch in batches {
    // ResetAssetSets can leave requests intact; unsubscribe first to bypass
    // Subscribe's identical-subscription shortcut when restoring our request
    // Apple also compares specifiers across all subscribers, so unchanged
    // aggregate demand can still skip configuration and a new download
    // The operations are separate; a failed Subscribe can leave the restored
    // request absent or partially applied
    let refresh = unsubscribeModelRequests(batch.names, subscriber: batch.subscriber)
    guard refresh == .success else { return refresh }
    let result = modelOperation(.subscribe(batch)) { error, reply in
      if let error {
        reply.finish(
          .failure, message: "Subscription failed; partial changes are possible: \(error)")
      } else {
        reply.finish(
          .success, message: "Subscription accepted; download completion unconfirmed")
      }
    }
    guard result == .success else { return result }
  }
  return .success
}

func unsubscribeModelRequests(_ names: [String], subscriber: String) -> ExitStatus {
  guard !names.isEmpty else { return .success }
  return modelOperation(.unsubscribe(subscriber: subscriber, names: names)) { error, reply in
    reply.finish(
      error == nil ? .success : .failure,
      message: error.map { "Unsubscribe reported an error; partial changes are possible: \($0)" }
        ?? "Unsubscribe accepted for selected download requests for \(subscriber)")
  }
}
