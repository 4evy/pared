import Algorithms
import AppKit
import Observation
import UniformTypeIdentifiers

struct GUIIssue: Identifiable {
  let id = UUID()
  let title: String
  let message: String
}

@MainActor
@Observable
final class GUIStore {
  let catalog: Catalog?
  let features: [FeaturePresentation]
  private let runner: GUICommandRunner
  var section: GUISection? = .overview
  var selectedFeature: String? = "writingTools"
  var selectedModel: String? = "com.apple.modelcatalog"
  var search = ""
  var searchRequested = false
  var featureFilter: GUIFeatureFilter = .all
  var policyURL = Policy.defaultURL
  private(set) var policy = Policy()
  var draft = Policy()
  private(set) var policyExists = false
  private(set) var loaded = false
  private(set) var busy = false
  private(set) var refreshing = false
  private(set) var activity = ""
  private(set) var notice: String?
  private(set) var noticeDestination: GUISection?
  private(set) var policyError: String?
  private(set) var statusError: String?
  private(set) var profileError: String?
  private(set) var modelsError: String?
  private(set) var featureStatuses: [String: FeatureStatus] = [:]
  private(set) var modelStatuses: [String: ModelStatus] = [:]
  private(set) var profileStatus: ProfileInstallationStatus?
  private(set) var profileCheckedAt: Date?
  private(set) var modelsCheckedAt: Date?
  private(set) var profileNeedsReplacement = false
  private(set) var lastDiagnostics = ""
  var issue: GUIIssue?
  var review: GUIReview?
  private(set) var downloadPreparation: String?

  init(policyURL: URL? = nil) {
    if let policyURL { self.policyURL = policyURL.standardizedFileURL }
    runner = GUICommandRunner(
      executable: Bundle.main.executableURL
        ?? URL(fileURLWithPath: CommandLine.arguments[0]))
    do {
      catalog = try Catalog.load()
    } catch {
      catalog = nil
      policyError = String(describing: error)
    }
    features = catalog?.presentations ?? []
  }

  var choiceCounts: [FeatureChoiceCount] {
    let counts = features.reduce(into: [FeatureState: Int]()) { counts, feature in
      counts[draft.state(feature.id), default: 0] += 1
    }
    return FeatureState.allCases.map {
      FeatureChoiceCount(state: $0, count: counts[$0, default: 0])
    }
  }

  var featureGroups: [FeaturePresentationGroup] {
    let groups = Dictionary(grouping: filteredFeatures, by: \.group)
    return FeatureGroup.allCases.compactMap { group in
      groups[group].map { FeaturePresentationGroup(group: group, features: $0) }
    }
  }

  func presentation(_ name: String) -> FeaturePresentation {
    catalog?.presentation(name) ?? FeaturePresentation(name)
  }

  func modelTitle(_ assetSet: String) -> String { catalog?.modelTitle(assetSet) ?? assetSet }

  var changedNames: [String] {
    guard let catalog else { return [] }
    return draft.changedFeatureNames(from: policy, in: catalog)
  }

  var hasChanges: Bool { !changedNames.isEmpty }

  var working: Bool { busy || refreshing }

  var canEditChoices: Bool {
    loaded && policyError == nil && !working && !readOnly
  }

  var downloadFeatures: [FeaturePresentation] {
    features.filter { catalog?.features[$0.id]?.recovery != nil }
      .sorted(
        using: KeyPathComparator(\.title, comparator: String.StandardComparator.localizedStandard))
  }

  func reviewQuickAction(_ action: GUIQuickAction) {
    guard canEditChoices else { return }
    review = .quickAction(action)
  }

  func confirmQuickAction() {
    guard canEditChoices, case .quickAction(let action) = review else { return }
    review = nil
    switch action {
    case .turnOffAll, .turnOffAndRemoveAll:
      downloadPreparation = nil
      setAll(.disabled)
    case .enableFeature(let name):
      guard catalog?.features[name]?.recovery != nil else { return }
      draft.features[name] = .enabled
      downloadPreparation = name
    }
    if canSave {
      saveChoices(reviewRemoval: action == .turnOffAndRemoveAll)
    } else if action == .turnOffAndRemoveAll {
      reviewCleanup()
    }
  }

  var policyStateTitle: String {
    if policyError != nil { return "Settings unavailable" }
    if !loaded { return "Loading settings…" }
    if readOnly { return "Managed by Nix" }
    if !policyExists { return "Not set up yet" }
    return hasChanges ? "Unsaved changes" : "Saved choices"
  }

  var savedPolicyRequirement: String? {
    if policyError != nil { return "Open a valid settings file." }
    if !loaded { return "Loading settings…" }
    if busy { return "Wait for the operation to finish." }
    if refreshing { return "Checking status…" }
    if !policyExists { return "Save your choices first." }
    if hasChanges { return "Save or discard changes first." }
    return nil
  }

  var filteredFeatures: [FeaturePresentation] {
    features.filter { feature in
      let matchesSearch =
        search.isEmpty
        || feature.title.localizedCaseInsensitiveContains(search)
        || (catalog?.features[feature.id]?.description.localizedCaseInsensitiveContains(search)
          == true)
        || feature.id.localizedCaseInsensitiveContains(search)
      return matchesSearch
        && featureFilter.includes(
          feature.id, draft: draft, saved: policy,
          status: policyExists ? featureStatuses[feature.id] : nil)
    }
  }

  func selectVisibleFeature() {
    let visible = filteredFeatures
    if !visible.contains(where: { $0.id == selectedFeature }) {
      selectedFeature = featureGroups.first?.features.first?.id
    }
  }

  func showChanges() {
    showFeatures(matching: .changes)
  }

  func showFeatures(matching filter: GUIFeatureFilter) {
    section = .features
    search = ""
    featureFilter = filter
    selectVisibleFeature()
  }

  func reapply(_ name: String) {
    guard canUseSavedPolicy, !readOnly, let status = featureStatuses[name],
      status.hasMismatch, !status.hasForcedMismatch
    else { return }
    perform(
      title: "Reapplying saved settings…", command: .apply, names: [name],
      success: "Reapplied local settings for \(presentation(name).title). Reopen affected apps.")
  }

  func findFeatures() {
    section = .features
    searchRequested = true
  }

  func setFeature(_ name: String, to state: FeatureState) {
    guard canEditChoices, catalog?.features[name] != nil else { return }
    draft.features[name] = state
  }

  func dismissNotice() {
    notice = nil
    noticeDestination = nil
  }

  var readOnly: Bool {
    policyURL.resolvingSymlinksInPath().path.hasPrefix("/nix/store/")
  }

  var canSave: Bool {
    loaded && policyError == nil && !working && !readOnly && (hasChanges || !policyExists)
  }

  var canUseSavedPolicy: Bool {
    loaded && policyError == nil && !working && !hasChanges && policyExists
  }

  var cleanupTargets: [String] {
    guard let catalog else { return [] }
    return policy.cleanupTargets(catalog)
  }

  func setAll(_ state: FeatureState) {
    guard canEditChoices else { return }
    draft.set(state, for: features.map(\.id))
  }

  func refresh() {
    guard !working, catalog != nil else { return }
    refreshing = true
    activity = "Checking settings…"
    Task {
      await reload(replaceDraft: !hasChanges)
      refreshing = false
    }
  }

  private func reload(replaceDraft: Bool) async {
    guard let catalog else { return }
    do {
      let current = try Policy.load(
        policyURL, explicit: policyURL != Policy.defaultURL, catalog: catalog)
      if replaceDraft {
        policy = current
        draft = current
        policyExists = FileManager.default.fileExists(atPath: policyURL.path)
      }
      policyError = nil
      loaded = true
    } catch {
      policyError = String(describing: error)
      loaded = false
      featureStatuses = [:]
      modelStatuses = [:]
      profileStatus = nil
      return
    }
    // Read an unsaved default policy without creating it on first launch
    let queryURL: URL? = policyExists || policyURL != Policy.defaultURL ? policyURL : nil
    do {
      let result = try await runner.run(.status, policyURL: queryURL)
      try result.requireSuccess()
      featureStatuses = try result.decode([String: FeatureStatus].self)
      statusError = nil
    } catch {
      featureStatuses = [:]
      statusError = String(describing: error)
    }
    activity = "Checking profile…"
    do {
      let result = try await runner.run(.profileStatus, policyURL: queryURL)
      // An absent profile exits 1 with valid JSON; query failures have no
      // status
      if result.standardOutput.isEmpty { try result.requireSuccess() }
      profileStatus = try result.decode(ProfileInstallationStatus.self)
      profileError = nil
    } catch {
      profileStatus = nil
      profileError = String(describing: error)
    }
    profileCheckedAt = Date()
    activity = "Checking models…"
    do {
      let result = try await runner.run(.models, policyURL: queryURL)
      if result.standardOutput.isEmpty { try result.requireSuccess() }
      modelStatuses = try result.decode([ModelStatus].self)
        .keyed(by: \.assetSet, resolvingConflictsWith: { _, first, _ in first })
      modelsError = nil
    } catch {
      modelStatuses = [:]
      modelsError = String(describing: error)
    }
    modelsCheckedAt = Date()
  }

  private func verifyPolicyUnchanged() throws {
    guard let catalog, loaded, policyError == nil else {
      throw CLIError("Open a valid settings file.")
    }
    let exists = FileManager.default.fileExists(atPath: policyURL.path)
    let current = try Policy.load(
      policyURL, explicit: policyURL != Policy.defaultURL, catalog: catalog)
    guard exists == policyExists, current == policy else {
      throw CLIError(
        "The policy changed outside Pared. Discard unsaved changes and refresh."
      )
    }
  }

  func save() {
    saveChoices(reviewRemoval: false)
  }

  private func saveChoices(reviewRemoval: Bool) {
    guard canSave else { return }
    let names = policyExists ? changedNames : features.map(\.id)
    let requested = draft
    busy = true
    activity = "Saving settings…"
    notice = nil
    Task {
      var diagnostics: [String] = []
      var beganSaving = false
      var saved = false
      do {
        try verifyPolicyUnchanged()
        let groups = Dictionary(grouping: names, by: requested.state)
        for command in Command.allCases {
          guard let state = command.desiredState else { continue }
          guard let selected = groups[state], !selected.isEmpty else { continue }
          beganSaving = true
          let result = try await runner.run(command, names: selected, policyURL: policyURL)
          diagnostics.append(result.diagnostics)
          try result.requireSuccess()
        }
        profileNeedsReplacement = true
        notice =
          "Choices saved. Install the updated profile in System Settings to apply its controls."
        noticeDestination = .profile
        lastDiagnostics = diagnostics.joined(separator: "\n\n")
        await reload(replaceDraft: true)
        saved = loaded && !hasChanges
      } catch {
        lastDiagnostics = diagnostics.joined(separator: "\n\n")
        issue = GUIIssue(
          title: "Couldn’t save all settings",
          message: String(describing: error)
            + (beganSaving
              ? "\n\nSome changes may have been saved. Check the policy before retrying."
              : ""))
        if beganSaving {
          profileNeedsReplacement = true
          await reload(replaceDraft: true)
          draft = requested
        }
      }
      busy = false
      if saved && reviewRemoval { reviewCleanup() }
    }
  }

  func discardChanges() {
    guard !working else { return }
    draft = policy
    refresh()
  }

  func choosePolicy() {
    guard !working else { return }
    let panel = NSOpenPanel()
    panel.title = "Open Settings File"
    panel.allowedContentTypes = [.json]
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    guard panel.runModal() == .OK, let url = panel.url else { return }
    switchPolicy(to: url)
  }

  func useDefaultPolicy() {
    guard !working else { return }
    switchPolicy(to: Policy.defaultURL)
  }

  private func switchPolicy(to url: URL) {
    guard url != policyURL, confirmDiscardIfNeeded() else { return }
    policyURL = url
    policy = Policy()
    draft = policy
    loaded = false
    policyExists = false
    featureStatuses = [:]
    modelStatuses = [:]
    profileStatus = nil
    profileCheckedAt = nil
    modelsCheckedAt = nil
    featureFilter = .all
    search = ""
    statusError = nil
    modelsError = nil
    profileError = nil
    profileNeedsReplacement = false
    downloadPreparation = nil
    review = nil
    lastDiagnostics = ""
    notice = nil
    noticeDestination = nil
    refresh()
  }

  func confirmDiscardIfNeeded() -> Bool {
    guard hasChanges else { return true }
    let alert = NSAlert()
    alert.messageText = "Discard unsaved changes?"
    alert.informativeText = "You’ll lose your unsaved feature choices."
    alert.addButton(withTitle: "Keep Editing")
    alert.addButton(withTitle: "Discard Changes")
    return alert.runModal() == .alertSecondButtonReturn
  }

  func openProfile() {
    guard canUseSavedPolicy else { return }
    perform(
      title: "Opening profile installer…", command: .openProfile,
      success:
        "Finish installing in System Settings, then refresh Pared.")
  }

  func exportProfile() {
    guard canUseSavedPolicy, let catalog else { return }
    let panel = NSSavePanel()
    panel.title = "Export Configuration Profile"
    panel.nameFieldStringValue = Artifacts.profileFilename
    panel.allowedContentTypes = [UTType(filenameExtension: "mobileconfig") ?? .data]
    guard panel.runModal() == .OK, let url = panel.url else { return }
    do {
      try verifyPolicyUnchanged()
      guard url.resolvingSymlinksInPath() != policyURL.resolvingSymlinksInPath() else {
        throw CLIError("Choose another location to avoid overwriting your policy.")
      }
      try profileData(policy: policy, catalog: catalog).write(to: url, options: .atomic)
      notice = "Profile exported. Install it in System Settings to apply its controls."
      noticeDestination = .profile
    } catch {
      issue = GUIIssue(title: "Couldn’t export profile", message: String(describing: error))
    }
  }

  func reviewCleanup() {
    guard canUseSavedPolicy, !cleanupTargets.isEmpty else { return }
    performActivity(
      title: "Preparing removal preview…", failureTitle: "Removal preview unavailable"
    ) { [self] in
      try verifyPolicyUnchanged()
      let result = try await runner.run(
        .cleanup, policyURL: policyURL, cleanupReview: true)
      try result.requireSuccess()
      let plan = try result.decode(ModelCleanupPlan.self)
      guard (plan.targets + plan.skipped.map(\.name)).sorted() == cleanupTargets.sorted() else {
        throw CLIError("The removal preview changed. Refresh and review it again.")
      }
      review = .cleanup(ModelCleanupOffer(plan: plan))
    }
  }

  func removeReviewedModels() {
    guard canUseSavedPolicy, case .cleanup(let offer) = review, !offer.targets.isEmpty else {
      return
    }
    let reviewed = offer.targets
    review = nil
    guard Set(reviewed).isSubset(of: Set(cleanupTargets)) else {
      issue = GUIIssue(
        title: "Removal preview changed", message: "Review the model selection again.")
      return
    }
    perform(
      title: "Requesting model removal…", command: .cleanup,
      success:
        "No model folders remain for the selected sets. Pared didn’t measure disk space freed.",
      reviewedTargets: reviewed
    )
  }

  func download(_ name: String) {
    guard canUseSavedPolicy, policy.state(name) == .enabled,
      catalog?.features[name]?.recovery != nil
    else { return }
    perform(
      title: "Requesting download…", command: .download, names: [name],
      success:
        "Background download requested for \(presentation(name).title). Refresh to check status."
    )
  }

  private func performActivity(
    title: String, failureTitle: String, refreshAfterward: Bool = false,
    operation: @escaping @MainActor () async throws -> Void
  ) {
    busy = true
    activity = title
    Task {
      defer { busy = false }
      do {
        try await operation()
      } catch {
        issue = GUIIssue(title: failureTitle, message: String(describing: error))
      }
      if refreshAfterward { await reload(replaceDraft: true) }
    }
  }

  private func perform(
    title: String, command: Command, names: [String] = [], success: String,
    reviewedTargets: [String]? = nil
  ) {
    notice = nil
    performActivity(
      title: title, failureTitle: "Operation failed", refreshAfterward: true
    ) { [self] in
      try verifyPolicyUnchanged()
      let result: GUICommandResult
      if let reviewedTargets {
        result = try await runner.cleanup(
          reviewedTargets: reviewedTargets, policy: policy, policyURL: policyURL)
      } else {
        result = try await runner.run(command, names: names, policyURL: policyURL)
      }
      lastDiagnostics = result.diagnostics
      if command == .cleanup,
        result.terminationStatus == .exited(ExitStatus.verificationUnavailable.rawValue)
      {
        issue = GUIIssue(
          title: result.diagnostics.contains(ModelEliminationEvidence.confirmation)
            ? "Daemon reported elimination; folder verification unavailable"
            : "Removal requested; verification unavailable",
          message:
            "macOS accepted the request, but Pared couldn’t inspect all selected model folders. Follow the access instructions below, then refresh model status to check without retrying removal.\n\n\(result.diagnostics)"
        )
      } else if command == .cleanup,
        result.terminationStatus == .exited(ExitStatus.failure.rawValue),
        let reviewedTargets, let catalog
      {
        let assets = try catalog.modelAssets(reviewedTargets)
        let holders = try await modelHolders(assets)
        if !holders.isEmpty {
          lastDiagnostics +=
            "\nProcesses with selected model files open:\n"
            + holders.map {
              "\($0.name) (PID \($0.pid))"
                + ($0.canForceQuit ? "" : " — identity unavailable; cannot force quit")
            }.joined(separator: "\n")
            + "\nOpen files alone don’t identify what blocked removal."
        }
        review = .modelUsers(ModelQuitOffer(assets: assets, holders: holders))
      } else {
        try result.requireSuccess()
        if command == .download, let name = names.first, downloadPreparation == name {
          downloadPreparation = nil
        }
        notice = success
        noticeDestination = command.isModelCommand ? .overview : .profile
      }
    }
  }

  func quitReviewedModelApps(force: Bool = false) {
    guard !working, case .modelUsers(let offer) = review else { return }
    review = nil
    performActivity(
      title: force ? "Force-quitting apps…" : "Asking apps to quit…",
      failureTitle: "Model cleanup failed", refreshAfterward: true
    ) { [self] in
      try verifyPolicyUnchanged()
      guard Set(offer.assets.map(\.name)).isSubset(of: Set(cleanupTargets)) else {
        throw CLIError("The eligible models changed. Review removal again.")
      }
      let messages: [String]
      let remaining: [ModelHolder]
      if force {
        let request = ModelHolderRequest(
          action: .force, assetSets: offer.assets.map(\.name), reviewed: offer.holders,
          policyURL: policyURL, policySnapshot: try JSONEncoder().encode(policy))
        let response =
          request.requiresAdministrator
          ? try await administratorModelHolders(request)
          : try await runModelHolderRequest(request)
        messages = response.messages
        remaining = response.holders
      } else {
        messages = try await quitModelHolders(offer.holders, assets: offer.assets)
        remaining = try await modelHolders(offer.assets)
      }
      lastDiagnostics += "\n" + messages.joined(separator: "\n")
      if force && remaining.isEmpty {
        try verifyPolicyUnchanged()
        let targets = offer.assets.map(\.name).sorted()
        guard Set(targets).isSubset(of: Set(cleanupTargets)) else {
          throw CLIError("The eligible models changed. Review removal again.")
        }
        let result = try await runner.cleanup(
          reviewedTargets: targets, policy: policy, policyURL: policyURL)
        lastDiagnostics += "\n" + result.diagnostics
        if result.terminationStatus == .exited(ExitStatus.verificationUnavailable.rawValue) {
          issue = GUIIssue(
            title: result.diagnostics.contains(ModelEliminationEvidence.confirmation)
              ? "Daemon reported elimination; folder verification unavailable"
              : "Removal requested; verification unavailable",
            message:
              "macOS accepted the retry, but Pared couldn’t inspect all selected model folders. Follow the access instructions below, then refresh model status.\n\n\(result.diagnostics)"
          )
        } else {
          try result.requireSuccess()
          notice =
            "Pared rechecked open files and retried removal. No selected model folders remain."
        }
      } else if force {
        review = .modelUsers(ModelQuitOffer(assets: offer.assets, holders: remaining))
        notice =
          "Some processes still have model files open or reopened them. Review the list before retrying."
      } else {
        notice = "Quit requests finished. Pared refreshed model status without retrying removal."
      }
      noticeDestination = .models
    }
  }

  func inspectModelHoldersAsAdministrator() {
    guard !working, case .modelUsers(let offer) = review else { return }
    busy = true
    activity = "Inspecting model users with administrator access…"
    Task {
      do {
        try verifyPolicyUnchanged()
        let response = try await administratorModelHolders(
          ModelHolderRequest(action: .inspect, assetSets: offer.assets.map(\.name), reviewed: []))
        review = .modelUsers(ModelQuitOffer(assets: offer.assets, holders: response.holders))
      } catch {
        review = nil
        issue = GUIIssue(
          title: "Couldn’t inspect model users", message: String(describing: error))
      }
      busy = false
    }
  }
}
