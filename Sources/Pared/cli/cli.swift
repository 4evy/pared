import Foundation

struct FeatureStatus: Codable {
  let desired: FeatureState
  let preferences: [PreferenceStatus]
  let managementRequired: Bool
  let modelAvailabilityOnly: Bool

  var hasMismatch: Bool { preferences.contains { $0.matchesPolicy == false } }
  var hasForcedMismatch: Bool { preferences.contains { $0.forced && $0.matchesPolicy == false } }
}

func executeCommand(
  _ command: Command, names requestedNames: [String], policyURL: URL?, dryRun: Bool,
  cleanupReview: Bool = false, reviewedAssetSets: [String]? = nil, keeping: [String] = []
) throws -> ExitStatus {
  let catalog = try Catalog.load()
  let url = policyURL ?? Policy.defaultURL
  let state = command.desiredState
  let names = try catalog.selectedFeatureNames(
    requestedNames, defaultingToAll: state == nil && command != .download)
  if command == .features {
    for name in catalog.featureNames {
      let feature = catalog.features[name]!
      let controls = catalog.controls(for: feature).joined(separator: ", ")
      print("\(name): \(feature.description) [\(controls)]")
    }
    return .success
  }
  if command == .check { return checkService(catalog: catalog) }
  var policy = try Policy.load(url, explicit: policyURL != nil, catalog: catalog)
  if let state {
    guard !names.isEmpty else {
      throw CLIError("\(command.rawValue) requires feature names or 'all'")
    }
    policy.set(state, for: names)
    try catalog.validateFeatureNames(keeping)
    policy.set(.enabled, for: keeping)
  }
  switch command {
  case .status:
    let status = Dictionary(
      uniqueKeysWithValues: names.lazy.map { name in
        let feature = catalog.features[name]!
        let desired = policy.state(name)
        return (
          name,
          FeatureStatus(
            desired: desired, preferences: feature.preferences.map {
              preferenceStatus($0, desired: desired)
            },
            managementRequired: catalog.hasProfileControls(feature) || !feature.declarations.isEmpty,
            modelAvailabilityOnly: feature.modelAvailabilityOnly)
        )
      })
    FileHandle.standardOutput.write(try jsonData(status))
    report("Status compares observed preferences with the policy, not enforcement.")
    let differences = names.filter { status[$0]?.hasMismatch == true }
    if !differences.isEmpty {
      report("Preferences differ from policy: \(differences.joined(separator: ", "))")
    }
  case .profile: FileHandle.standardOutput.write(try profileData(policy: policy, catalog: catalog))
  case .openProfile:
    try openProfileInstallation(policy: policy, catalog: catalog)
  case .profileStatus:
    return try reportProfileInstallation()
  case .declarations:
    FileHandle.standardOutput.write(try declarationData(policy: policy, catalog: catalog))
  case .download:
    return try recoverModels(names, policy: policy, catalog: catalog, dryRun: dryRun)
  case .models:
    let statuses = try modelStatus(catalog.assetSets(for: names).sorted(), catalog: catalog)
    FileHandle.standardOutput.write(try jsonData(statuses))
    return statuses.contains(where: \.hasErrors)
      ? .failure : .success
  case .cleanup:
    let requested = catalog.assetSets(for: names)
    var targets = policy.cleanupTargets(catalog).filter(requested.contains)
    if let reviewedAssetSets {
      let selection = Set(reviewedAssetSets)
      guard !selection.isEmpty,
        selection.count == reviewedAssetSets.count,
        selection.isSubset(of: targets)
      else {
        throw CLIError(
          "Select only eligible asset sets, without duplicates; no request sent")
      }
      targets = reviewedAssetSets.sorted()
    }
    if cleanupReview {
      FileHandle.standardOutput.write(
        try jsonData(ModelCleanupPlan.prepare(targets, catalog: catalog)))
      return .success
    }
    if dryRun {
      FileHandle.standardOutput.write(try jsonData(targets))
      return .success
    }
    return resetModels(targets, catalog: catalog)
  case .enable, .disable, .reset, .apply:
    if dryRun {
      FileHandle.standardOutput.write(try jsonData(policy))
      return .success
    }
    try persistPolicyChanges(
      policy: policy, url: url, catalog: catalog, names: names, reset: command == .reset)
  case .features, .check:
    preconditionFailure("Handled before policy loading")
  }
  return .success
}

func persistPolicyChanges(
  policy: Policy, url: URL, catalog: Catalog, names: [String], reset: Bool,
  reportArtifacts: Bool = true
) throws {
  if url.resolvingSymlinksInPath().path.hasPrefix("/nix/store/") {
    throw CLIError("Nix manages this policy. Change programs.pared.features and reactivate.")
  }
  let directory = url.deletingLastPathComponent()
  let outputs: InlineArray<
    2, (url: URL, encode: (Policy, Catalog) throws -> Data, label: String)
  > = [
    (
      directory.appendingPathComponent(Artifacts.profileFilename),
      profileData, "Install the updated profile for managed controls"
    ),
    (
      directory.appendingPathComponent(Artifacts.declarationsFilename),
      declarationData, "MDM declarations"
    ),
  ]
  let policyURL = url.standardizedFileURL.resolvingSymlinksInPath()
  guard
    !outputs.indices.contains(where: {
      outputs[$0].url.standardizedFileURL.resolvingSymlinksInPath() == policyURL
    })
  else {
    throw CLIError("Policy path conflicts with a generated file. Choose another filename.")
  }
  try policy.save(url)
  for index in outputs.indices {
    let output = outputs[index]
    try output.encode(policy, catalog).write(to: output.url, options: .atomic)
  }
  if reportArtifacts {
    report("Saved policy: \(url.path)")
    for index in outputs.indices {
      let output = outputs[index]
      report("\(output.label): \(output.url.path)")
    }
  }
  try applyPreferences(policy: policy, catalog: catalog, names: names, reset: reset)
  if reportArtifacts {
    report(
      "Reopen affected apps or log in again. You may need to download models. Update Nix-managed settings in Nix too."
    )
  }
}
