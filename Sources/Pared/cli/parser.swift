import ArgumentParser
import Foundation

struct ParedCLI: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "pared",
    abstract: "Manage Apple Intelligence features, profiles, and models",
    discussion: """
      Default policy: ~/Library/Application Support/pared/policy.json
      New policies disable all features. Use --policy FILE for an existing policy.
      Where supported, --dry-run previews changes without writing.

      enable and disable save settings without downloading or removing models.
      reset removes local preferences without restoring previous values.
      Install the profile in System Settings to apply supported managed controls.
      Replace it after each policy change, including reset.

      Enable siriVoiceTrigger separately for voice activation.
      Siri services can keep running with Siri disabled.
      """,
    version: String(decoding: PackageResources.VERSION, as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines),
    subcommands: [
      GUICommand.self, WizardCommand.self, FeaturesCommand.self, StatusCommand.self,
      EnableCommand.self, DisableCommand.self, ResetCommand.self, ApplyCommand.self,
      ProfileCommand.self, DeclarationsCommand.self, ModelsCommand.self,
    ])
}

struct PolicyOptions: ParsableArguments {
  @Option(
    name: .customLong("policy"),
    help: ArgumentHelp("Read an existing policy", valueName: "file"),
    completion: .file(),
    transform: { path in
      guard !path.isEmpty else { throw ValidationError("--policy requires a file path") }
      return URL(fileURLWithPath: path)
    })
  var url: URL?
}

extension CompletionKind {
  fileprivate static var features: CompletionKind {
    .custom { _, _, _ in
      (try? Catalog.load().featureNames).map { ["all"] + $0 } ?? ["all"]
    }
  }
}

private protocol PolicyCommand: ParsableCommand {
  static var operation: Command { get }
  static var abstract: String { get }
  var options: PolicyOptions { get }
  var features: [String] { get }
  var dryRun: Bool { get }
  func execute() throws -> ExitStatus
}

extension PolicyCommand {
  static var configuration: CommandConfiguration {
    CommandConfiguration(
      commandName: operation.commandName,
      abstract: abstract)
  }

  var features: [String] { [] }
  var dryRun: Bool { false }

  func execute() throws -> ExitStatus {
    try executeCommand(
      Self.operation, names: features, policyURL: options.url, dryRun: dryRun)
  }

  mutating func run() throws {
    let status = try execute()
    if status != .success { throw ExitCode(status.rawValue) }
  }
}

private struct FeaturesCommand: PolicyCommand {
  static let operation = Command.features
  static let abstract = "List features and their preference, profile, and model controls"
  @OptionGroup var options: PolicyOptions
}

private struct FeatureSelection: ParsableArguments {
  @Argument(help: "Feature names or 'all' (default: all)", completion: .features)
  var features: [String] = []

  func modelAssets() throws -> [ModelAssetSet] {
    let catalog = try Catalog.load()
    let names = try catalog.selectedFeatureNames(features, defaultingToAll: true)
    return try catalog.modelAssets(catalog.assetSets(for: names).sorted())
  }
}

private struct StatusCommand: PolicyCommand {
  static let operation = Command.status
  static let abstract = "Show desired policy and observed preferences as JSON"
  @OptionGroup var options: PolicyOptions
  @OptionGroup var selection: FeatureSelection
  var features: [String] { selection.features }
}

private struct FeatureChangeOptions: ParsableArguments {
  @OptionGroup var policy: PolicyOptions
  @Argument(help: "Feature names or 'all'", completion: .features) var features: [String]
  @Flag(help: "Preview the policy without writing") var dryRun = false
}

private protocol FeatureChangeCommand: PolicyCommand {
  var change: FeatureChangeOptions { get }
}

extension FeatureChangeCommand {
  var options: PolicyOptions { change.policy }
  var features: [String] { change.features }
  var dryRun: Bool { change.dryRun }
}

private struct EnableCommand: FeatureChangeCommand {
  static let operation = Command.enable
  static let abstract = "Enable features; save policy, profile, and MDM declarations"
  @OptionGroup var change: FeatureChangeOptions
}

private struct DisableCommand: FeatureChangeCommand {
  static let operation = Command.disable
  static let abstract = "Disable features; save policy, profile, and MDM declarations"
  @OptionGroup var change: FeatureChangeOptions
  @Option(
    help: ArgumentHelp(
      "With 'disable all', enable this feature instead; repeat to keep more", valueName: "feature"),
    completion: .custom { _, _, _ in (try? Catalog.load().featureNames) ?? [] })
  var keep: [String] = []

  func execute() throws -> ExitStatus {
    guard keep.isEmpty || features == ["all"] else {
      throw ValidationError("Use --keep only with 'disable all'")
    }
    return try executeCommand(
      .disable, names: features, policyURL: options.url, dryRun: dryRun, keeping: keep)
  }
}

private struct ResetCommand: FeatureChangeCommand {
  static let operation = Command.reset
  static let abstract = "Remove local preferences; mark features unmanaged"
  @OptionGroup var change: FeatureChangeOptions
}

private struct ApplyCommand: PolicyCommand {
  static let operation = Command.apply
  static let abstract = "Apply policy preferences; save profile and MDM declarations"
  @OptionGroup var options: PolicyOptions
  @OptionGroup var selection: FeatureSelection
  var features: [String] { selection.features }
  @Flag(help: "Preview the policy without writing") var dryRun = false
}

private struct DeclarationsCommand: PolicyCommand {
  static let operation = Command.declarations
  static let abstract = "Print macOS 27 MDM configuration declarations"
  @OptionGroup var options: PolicyOptions
}

private struct ProfileCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "profile", abstract: "Generate or inspect configuration profiles",
    discussion: """
      'profile status' checks installation, not enforcement. It exits 0 if
      installed and 1 if absent. Query failures are errors.

      macOS 26.4 deprecated the legacy AI restrictions. Their MDM replacements
      require supervised enrollment. Local profiles still enforce preferences.
      Replace older Pared profiles that redirect model downloads. These
      redirects can delay macOS updates.
      """,
    subcommands: [ProfileShowCommand.self, ProfileOpenCommand.self, ProfileStatusCommand.self])
}

private struct ProfileShowCommand: PolicyCommand {
  static let operation = Command.profile
  static let abstract = "Print the profile without installing it"
  @OptionGroup var options: PolicyOptions
}

private struct ProfileOpenCommand: PolicyCommand {
  static let operation = Command.openProfile
  static let abstract = "Generate a profile and open it in System Settings"
  @OptionGroup var options: PolicyOptions
}

private struct ProfileStatusCommand: PolicyCommand {
  static let operation = Command.profileStatus
  static let abstract = "Check installation and legacy model download redirects"
  @OptionGroup var options: PolicyOptions
}

private struct ModelsCommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "models", abstract: "Inspect, download, or remove model sets",
    discussion: """
      Test service access with 'pared models check'. Cleanup and download
      exit 69 if the check fails. Never retry an interrupted request without
      checking 'pared models status' first.

      Cleanup requires all known consumers of a set to be disabled. It exits 1
      if folders remain or 3 if macOS accepts removal but Pared can't verify it.
      For confirmed locks, close affected apps or restart, then check again.

      Access errors don't prove models are in use. Check Full Disk Access for
      the app running Pared. Reopen it and run 'pared models status'. Protected
      folders may require Apple entitlements that neither sudo nor Full Disk
      Access grants.

      Download requires an enabled feature with a catalog download mapping.
      An accepted request doesn't mean the download finished.
      Status shows a snapshot, not live progress. It exits 1 on query or
      inventory errors.
      """,
    subcommands: [
      ModelsStatusCommand.self, ModelsDownloadCommand.self, ModelsCleanupCommand.self,
      ModelsInventoryCommand.self,
      ModelsCheckCommand.self, ModelsHoldersCommand.self, ModelsHolderOperationCommand.self,
    ])
}

private struct ModelsHolderOperationCommand: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "holder-operation", shouldDisplay: false)
  @Argument var request: String

  mutating func run() async throws {
    guard request.count <= 64 * 1024, let data = Data(base64Encoded: request) else {
      throw CLIError("Invalid model-holder request")
    }
    let operation = try JSONDecoder().decode(ModelHolderRequest.self, from: data)
    let response = try await runModelHolderRequest(operation)
    FileHandle.standardOutput.write(try jsonData(response))
  }
}

private struct ModelsStatusCommand: PolicyCommand {
  static let operation = Command.models
  static let abstract = "Show model snapshots and local asset directories as JSON"
  @OptionGroup var options: PolicyOptions
  @OptionGroup var selection: FeatureSelection
  var features: [String] { selection.features }
}

private struct ModelsInventoryCommand: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "inventory",
    abstract: "List asset paths and metadata from Apple's daemon",
    discussion: """
      The daemon returns parsed metadata, not raw Info.plist or catalog XML.
      Pared omits decryption keys and doesn't read local asset contents.
      It doesn't subscribe to, download, lock, or remove assets.

      Pared sends Apple the device model and OS version, not device identifiers,
      to match reported assets against Apple's catalog. A verified empty
      inventory skips this request.

      Pared marks the listing incomplete unless filesystem metadata accounts
      for every entry. It exits 1 for incomplete listings or assets without
      a unique, exact catalog match.
      """)
  @OptionGroup var selection: FeatureSelection
  @Option(help: "Inspect one UAF asset type instead of features")
  var assetType: String?

  mutating func run() async throws {
    let types: [String]
    if let assetType {
      guard selection.features.isEmpty,
        assetType.wholeMatch(of: #/com\.apple\.MobileAsset\.UAF\.[A-Za-z0-9._-]*/#) != nil
      else { throw ValidationError("Use --asset-type with a UAF type and no feature names") }
      types = [assetType]
    } else {
      types = try selection.modelAssets().map(\.assetType)
    }
    let broker = ModelBrokerInventory()
    var reports: [ModelInventoryReport] = []
    for type in types {
      reports.append(await modelCatalogMetadata(broker.report(assetType: type)))
    }
    FileHandle.standardOutput.write(try jsonData(reports))
    if reports.contains(where: { !$0.complete }) { throw ExitCode(1) }
  }
}

private struct ModelsHoldersCommand: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "holders", abstract: "List apps and services with selected model files open",
    discussion: """
      Open files don't identify which process blocked removal. Your privileges
      may hide processes, so an empty list doesn't rule out locks.
      Pared won't quit apps or remove models.
      """)
  @OptionGroup var selection: FeatureSelection

  mutating func run() async throws {
    let holders = try await modelHolders(selection.modelAssets())
    FileHandle.standardOutput.write(try jsonData(holders))
    report("Privileges limit which open files appear. Pared didn't quit any processes.")
  }
}

private struct ModelsDownloadCommand: PolicyCommand {
  static let operation = Command.download
  static let abstract = "Ask Apple to download models for enabled features"
  @OptionGroup var options: PolicyOptions
  @Argument(help: "Enabled feature names or 'all'", completion: .features) var features: [String]
  @Flag(help: "Check and preview local model mappings without sending requests")
  var dryRun = false
}

private struct ModelsCleanupCommand: PolicyCommand {
  static let operation = Command.cleanup
  static let abstract = "Remove only models whose known consumers are disabled"
  @OptionGroup var options: PolicyOptions
  @Argument(help: "Feature names or 'all' (default: all)", completion: .features)
  var features: [String] = []
  @Flag(help: "Print eligible model sets without removing them") var dryRun = false
  @Flag(help: "List matching and skipped sets as JSON without removing them")
  var review = false
  @Option(
    name: .customLong("asset-set"),
    help: "Remove a reviewed eligible asset set; repeat for each set")
  var assetSets: [String] = []

  mutating func validate() throws {
    guard !(review && dryRun) else {
      throw ValidationError("Choose --review or --dry-run")
    }
  }

  func execute() throws -> ExitStatus {
    try executeCommand(
      .cleanup, names: features, policyURL: options.url, dryRun: dryRun,
      cleanupReview: review, reviewedAssetSets: assetSets.isEmpty ? nil : assetSets)
  }
}

private struct ModelsCheckCommand: PolicyCommand {
  static let operation = Command.check
  static let abstract = "Check service access by requesting a nonexistent asset set"
  @OptionGroup var options: PolicyOptions
}

private struct WizardCommand: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "wizard", abstract: "Open guided installation and feature setup",
    discussion: """
      Choose features, install the profile, review optional model cleanup,
      and install the command. Skip any step or return to the menu without
      undoing completed actions. The wizard accepts new paths for --policy.

      Use arrows to move, Enter to select, Space to toggle features, and /
      to search. Review, edit, or discard the full policy before saving.

      Nothing changes until you confirm. Approve the profile in System Settings.
      Installing the command leaves feature settings and models unchanged.
      """)

  @OptionGroup var options: PolicyOptions
  @Option(
    help: ArgumentHelp("Suggested installation directory (default: ~/.local)", valueName: "dir"),
    completion: .directory, transform: wizardPrefix)
  var prefix: URL?

  mutating func run() async throws {
    let status = try await runWizard(prefix: prefix, policyURL: options.url)
    if status != .success { throw ExitCode(status.rawValue) }
  }
}

private struct GUICommand: ParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "gui", abstract: "Open the macOS app")
  @OptionGroup var options: PolicyOptions

  mutating func run() {
    let policyURL = options.url
    MainActor.assumeIsolated {
      ParedApp.initialPolicyURL = policyURL
      ParedApp.main()
    }
  }
}
