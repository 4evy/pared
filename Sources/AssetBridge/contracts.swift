import Foundation
import ObjectiveC

enum BridgeContract: String {
  case allocation = "ParedAllocationAPI"
  case configurationManager = "ParedConfigurationManagerAPI"
  case assetSetUsage = "ParedAssetSetUsageAPI"
  case assetSetConfiguration = "ParedAssetSetConfigurationAPI"
  case subscriptionValues = "ParedSubscriptionValuesAPI"
  case subscription = "ParedSubscriptionAPI"
  case serviceInterface = "ParedServiceInterfaceAPI"
  case operationService = "ParedServiceAPI"
  case diagnosticService = "ParedDiagnosticServiceAPI"
  case operationReceiver = "ParedOperationReceiverAPI"
  case diagnosticReceiver = "ParedDiagnosticReceiverAPI"
  case messageSignature = "ParedMessageSignatureAPI"
  case catalogConfiguration = "ParedCatalogConfigurationAPI"
  case catalogConfigurationValues = "ParedCatalogConfigurationValuesAPI"
  case autoAssetManager = "ParedAutoAssetManagerAPI"
  case assetSetStatusObjects = "ParedAssetSetStatusObjectsAPI"
  case assetSetStatusScalars = "ParedAssetSetStatusScalarsAPI"
  case downloadedEntry = "ParedDownloadedEntryAPI"
  case autoAssetSelector = "ParedAutoAssetSelectorAPI"
  case secureCoding = "NSSecureCoding"
  case coding = "NSCoding"
}

// tools/inspect reports live encodings, property attributes and unslid IMPs
// for comparison in Ghidra
// These protocols describe signatures, not conformance. Foundation types name
// the expected values but still encode as @, so check the actual objects too

// UnifiedAssetFramework: UAFConfigurationManager → UAFAssetSetConfiguration
@objc protocol ConfigurationManagerContract {
  static func defaultManager() -> AnyObject?
  @objc(getAssetSet:) func assetSet(_ name: NSString) -> AnyObject?
  @objc(getAssetSetUsagesForUsageAlias:usageAliasValue:) func usages(
    _ alias: NSString, value: NSString
  ) -> NSDictionary?
}

@objc private protocol AssetSetUsageContract {
  var usageTypes: NSArray? { get }
  var usageValues: NSDictionary? { get }
}

@objc private protocol AssetSetConfigurationContract {
  var autoAssetType: NSString? { get }
}

// UAFAssetSetSubscription declares copy properties, but its three-argument
// initializer passes nil for expires: and the designated initializer stores
// strong references. Snapshot nested inputs before handing them to Apple
@objc private protocol SubscriptionValuesContract {
  var name: NSString? { get }
  var assetSets: NSDictionary? { get }
  var usageAliases: NSDictionary? { get }
  var expiration: NSDate? { get }
}

@objc protocol SubscriptionContract {
  @objc(initWithName:assetSets:usageAliases:) func initialize(
    _ name: NSString, sets: NSDictionary, aliases: NSDictionary
  ) -> AnyObject?
  @objc(isValid:error:) func valid(
    _ manager: AnyObject, error: AutoreleasingUnsafeMutablePointer<AnyObject?>
  ) -> ObjCBool
}

// UAFXPCProxyServiceInterface builds the UAFXPCProxyService class allowlists
// The service methods are oneway; their blocks carry the actual replies
@objc private protocol ServiceInterfaceContract {
  static func defaultInterface() -> NSXPCInterface?
}

@objc protocol OperationReceiverContract {
  @objc(operationWithConfig:completion:) func operation(
    _ configuration: NSDictionary, completion: @escaping BridgeCompletion)
}

typealias BridgeDiagnosticCompletion = @convention(block) (NSString?, NSError?) -> Void

@objc protocol DiagnosticReceiverContract {
  @objc(diagnosticInformation:) func diagnostic(_ completion: @escaping BridgeDiagnosticCompletion)
}

@objc protocol MessageSignatureContract {
  @objc(methodSignatureForSelector:) func signature(_ selector: Selector) -> AnyObject?
}

// MobileAssetDaemon: +[DownloadManager(Pallas) pallasConfigurationForAssetType:]
// returns MAPallasConfiguration, with strings rather than NSUUID and NSURL
@objc private protocol CatalogConfigurationContract {
  @objc(pallasConfigurationForAssetType:) static func configuration(_ type: NSString) -> AnyObject?
}

@objc private protocol CatalogConfigurationValuesContract {
  var uuid: NSString? { get }
  var url: NSString? { get }
}

// UAFAutoAssetManager locks the latest instance and ends the lock before
// returning MobileAsset's MAAutoAssetSetStatus. Unlock errors matter too
@objc private protocol AutoAssetManagerContract {
  @objc(latestStatusForClients:error:) static func status(
    _ name: NSString, error: AutoreleasingUnsafeMutablePointer<AnyObject?>
  ) -> AnyObject?
}

@objc private protocol AssetSetStatusObjectsContract {
  var latestDownloadedAtomicInstance: NSString? { get }
  var configuredAssetEntries: NSArray? { get }
  // Apple's "Dowloaded" getter returns MAAutoAssetSetAtomicEntry objects
  var latestDowloadedAtomicInstanceEntries: NSArray? { get }
}

@objc private protocol AssetSetStatusScalarsContract {
  var downloadedNetworkBytes: Int64 { get }
  var downloadedFilesystemBytes: Int64 { get }
  var vendingAtomicInstanceForConfiguredEntries: ObjCBool { get }
}

@objc private protocol DownloadedEntryContract {
  var assetID: NSString? { get }
  var fullAssetSelector: AnyObject? { get }
}

// MAAutoAssetSetAtomicEntry.fullAssetSelector is an MAAutoAssetSelector
@objc private protocol AutoAssetSelectorContract {
  var assetType: NSString? { get }
  var assetSpecifier: NSString? { get }
  var assetVersion: NSString? { get }
}

// Swift cannot declare alloc or the XPC oneway qualifier
// Derive their encodings from NSObject and the compiled receiver contracts
private func allocationContract() -> Protocol {
  let declaration = objc_allocateProtocol("ParedSwiftAllocationContract")!
  let selector = NSSelectorFromString("alloc")
  let method = class_getClassMethod(NSObject.self, selector)!
  protocol_addMethodDescription(declaration, selector, method_getTypeEncoding(method), true, false)
  objc_registerProtocol(declaration)
  return declaration
}

private func onewayContract(_ name: String, receiver: Protocol) -> Protocol {
  let declaration = objc_allocateProtocol(name)!
  var count: UInt32 = 0
  let methods = protocol_copyMethodDescriptionList(receiver, true, true, &count)!
  defer { free(methods) }
  for method in UnsafeBufferPointer(start: methods, count: Int(count)) {
    let encoding = "V" + String(cString: method.types!)
    encoding.withCString {
      protocol_addMethodDescription(declaration, method.name!, $0, true, true)
    }
  }
  objc_registerProtocol(declaration)
  return declaration
}

// Swift initializes this once before any bridge call registers special cases
nonisolated(unsafe) let bridgeContracts: [BridgeContract: Protocol] = [
  .allocation: allocationContract(),
  .configurationManager: ConfigurationManagerContract.self,
  .assetSetUsage: AssetSetUsageContract.self,
  .assetSetConfiguration: AssetSetConfigurationContract.self,
  .subscriptionValues: SubscriptionValuesContract.self,
  .subscription: SubscriptionContract.self,
  .serviceInterface: ServiceInterfaceContract.self,
  .operationService: onewayContract(
    "ParedSwiftOperationServiceContract", receiver: OperationReceiverContract.self),
  .diagnosticService: onewayContract(
    "ParedSwiftDiagnosticServiceContract", receiver: DiagnosticReceiverContract.self),
  .operationReceiver: OperationReceiverContract.self,
  .diagnosticReceiver: DiagnosticReceiverContract.self,
  .messageSignature: MessageSignatureContract.self,
  .catalogConfiguration: CatalogConfigurationContract.self,
  .catalogConfigurationValues: CatalogConfigurationValuesContract.self,
  .autoAssetManager: AutoAssetManagerContract.self,
  .assetSetStatusObjects: AssetSetStatusObjectsContract.self,
  .assetSetStatusScalars: AssetSetStatusScalarsContract.self,
  .downloadedEntry: DownloadedEntryContract.self,
  .autoAssetSelector: AutoAssetSelectorContract.self,
  .secureCoding: NSSecureCoding.self,
  .coding: NSCoding.self,
]
