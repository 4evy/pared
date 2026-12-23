import Foundation

enum FeatureState: String, CaseIterable, Codable {
  case enabled, disabled, unmanaged
}

struct Policy: Codable, Equatable {
  static let supportedSchemaVersion = 1
  var schemaVersion = supportedSchemaVersion
  var defaultState: FeatureState = .disabled
  var features: [String: FeatureState] = [:]

  func state(_ name: String) -> FeatureState { features[name, default: defaultState] }

  mutating func set(_ state: FeatureState, for names: some Sequence<String>) {
    for name in names { features[name] = state }
  }

  func managedFeatures(in catalog: Catalog) -> some Sequence<(feature: Feature, enabled: Bool)> {
    catalog.features.lazy.compactMap { name, feature in
      switch state(name) {
      case .enabled: (feature, true)
      case .disabled: (feature, false)
      case .unmanaged: nil
      }
    }
  }

  func changedFeatureNames(from original: Policy, in catalog: Catalog) -> [String] {
    catalog.featureNames.filter { state($0) != original.state($0) }
  }

  func validate(_ catalog: Catalog) throws(CLIError) {
    guard schemaVersion == Self.supportedSchemaVersion else {
      throw CLIError("Unsupported policy schema version: \(schemaVersion)")
    }
    try catalog.validateFeatureNames(features.keys)
  }

  static var defaultURL: URL {
    FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent(Artifacts.applicationDirectory, isDirectory: true)
      .appendingPathComponent(Artifacts.policyFilename)
  }

  static func load(_ url: URL, explicit: Bool, catalog: Catalog) throws -> Policy {
    if !explicit, try itemType(url) == nil {
      var parent = url.deletingLastPathComponent()
      while parent.path != "/", try itemType(parent) == nil {
        parent.deleteLastPathComponent()
      }
      // A missing policy behind a broken directory link is not a new policy
      var isDirectory: ObjCBool = false
      guard FileManager.default.fileExists(atPath: parent.path, isDirectory: &isDirectory),
        isDirectory.boolValue
      else { throw CLIError("Policy directory is unavailable: \(parent.path)") }
      return Policy()
    }
    let policy = try JSONDecoder().decode(Policy.self, from: Data(contentsOf: url))
    try policy.validate(catalog)
    return policy
  }

  func save(_ url: URL) throws {
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try jsonData(self).write(to: url, options: .atomic)
  }

  // Remove a shared model only when every consumer in the catalog is disabled
  // This protects known consumers; the catalog may omit Apple dependencies
  func cleanupTargets(_ catalog: Catalog) -> [String] {
    catalog.assetTypes.keys.filter { assetSet in
      let consumers = catalog.consumers(of: assetSet)
      return !consumers.isEmpty && consumers.allSatisfy { state($0) == .disabled }
    }.sorted()
  }
}

func jsonData<T: Encodable>(_ value: T) throws -> Data {
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
  var data = try encoder.encode(value)
  data.append(0x0a)
  return data
}
