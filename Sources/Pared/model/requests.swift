import AssetBridge
import Foundation

struct ModelAssetSet {
  let name: String
  let assetType: String

  func validateConfiguration() throws(CLIError) {
    guard paredAssetTypeForSet(name) == assetType else {
      throw CLIError("Asset type does not match the catalog for \(name); no request sent")
    }
  }
}

struct ModelDownload {
  let recovery: ModelRecovery
  let native: ParedAssetSubscription

  init(_ recovery: ModelRecovery, feature: Feature) throws {
    var error: NSError?
    guard
      let native = paredSubscription(
        recovery.name,
        (recovery.assetSetUsages ?? [:]).mapValues { $0.mapValues(\.rawValue) },
        recovery.usageAliases, &error)
    else {
      if let error { throw error }
      throw CLIError("Cannot construct download subscription; no request sent")
    }
    // A valid Apple alias can still expand outside this feature's scope
    let resolved = native.resolvedAssetSets
    guard resolved.isSuperset(of: feature.assetSets),
      resolved.isSubset(of: feature.downloadAssetSets)
    else { throw CLIError("Download no longer matches the catalog for \(recovery.name)") }
    self.recovery = recovery
    self.native = native
  }

  var preview: ModelRecovery {
    var request = recovery
    request.additionalAssetSets = recovery.additionalAssetSets?.filter(
      native.resolvedAssetSets.contains)
    return request
  }
}

struct ModelSubscriptionBatch {
  let subscriber: String
  private let subscriptions: [ModelDownload]

  var names: [String] { subscriptions.map(\.recovery.name) }

  // Prepare every replacement before removing or sending any requests
  static func prepare(_ downloads: [ModelDownload]) throws -> [Self] {
    try Dictionary(grouping: downloads, by: \.recovery.subscriber)
      .sorted { $0.key < $1.key }
      .map { subscriber, subscriptions in
        guard Set(subscriptions.lazy.map(\.recovery.name)).count == subscriptions.count else {
          throw CLIError("Download requests require unique names; no request sent")
        }
        return Self(subscriber: subscriber, subscriptions: subscriptions)
      }
  }

  fileprivate func send(
    to service: ParedOperationService, completion: @escaping @Sendable (Error?) -> Void,
    error: inout NSError?
  ) -> Bool {
    paredPerformSubscribe(service, subscriber, subscriptions.map(\.native), completion, &error)
  }
}

// A reset always names exactly one set; omitting AssetSets resets every set
enum ModelOperation {
  case reset(assetSet: String)
  case subscribe(ModelSubscriptionBatch)
  case unsubscribe(subscriber: String, names: [String])

  func send(to service: ParedOperationService, completion: @escaping @Sendable (Error?) -> Void)
    throws
  {
    var error: NSError?
    let sent =
      switch self {
      case .reset(let assetSet):
        paredPerformReset(service, [assetSet], completion, &error)
      case .subscribe(let batch):
        batch.send(to: service, completion: completion, error: &error)
      case .unsubscribe(let subscriber, let names):
        paredPerformUnsubscribe(service, subscriber, names, completion, &error)
      }
    guard sent else {
      if let error { throw error }
      throw CLIError("The bridge rejected the model request")
    }
  }
}
