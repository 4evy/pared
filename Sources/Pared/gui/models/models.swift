import SwiftUI

extension GUIStore {
  var removalSummary: String {
    if policyError != nil { return "Settings unavailable" }
    if !loaded { return "Loading settings…" }
    guard policyExists else { return "Save feature choices to review removal." }
    if hasChanges { return "Save or discard changes to review removal." }
    let count = cleanupTargets.count
    if count == 0 { return "Saved choices keep all model sets." }
    return count == 1
      ? "1 model set eligible for removal"
      : "\(count) model sets eligible for removal"
  }
}

struct ModelsPane: View {
  @Bindable var store: GUIStore
  @GUIState private var sortOrder = [KeyPathComparator(\ModelRow.title)]
  @GUIState private var showsDownloads = false
  @GUIState private var compact = false

  private var modelRows: [ModelRow] {
    (store.catalog?.assetTypes.keys.sorted() ?? []).map { asset in
      let status = store.modelStatuses[asset]
      return ModelRow(
        id: asset, title: store.modelTitle(asset),
        snapshot: status?.summary ?? "Not checked yet",
        reportedBytes: status?.localSnapshot?.downloadedFilesystemBytes,
        policy: !store.policyExists
          ? "Not saved" : store.cleanupTargets.contains(asset) ? "Eligible" : "Retained")
    }.sorted(using: sortOrder)
  }

  var body: some View {
    GUIPage(spacing: 18, maximumWidth: 860) {
      HStack {
        PageHeading(
          title: "Model Files", description: store.removalSummary, symbol: "internaldrive")
        GUIActionButton(store: store, action: .reviewRemoval, title: "Review Removal…")
          .controlSize(.large)
          .help(store.savedPolicyRequirement ?? "Review eligible models")
      }
      if let requirement = store.savedPolicyRequirement, store.policyExists && !store.hasChanges {
        Text("Only saved choices affect eligibility. \(requirement)")
          .font(.callout).foregroundStyle(.secondary)
      }
      if let error = store.modelsError {
        InlineMessage(
          title: "Model status unavailable", message: error,
          symbol: "exclamationmark.triangle", isError: true)
      }
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Text("Model Snapshots").font(.headline).accessibilityAddTraits(.isHeader)
          Spacer()
          if let checkedAt = store.modelsCheckedAt {
            Text("Last checked \(checkedAt, style: .time)")
              .font(.callout).foregroundStyle(.secondary)
          }
        }
        Table(modelRows, selection: $store.selectedModel, sortOrder: $sortOrder) {
          TableColumn("Model", value: \.title) { row in
            VStack(alignment: .leading, spacing: 2) {
              Text(row.title)
              if compact {
                Text(row.snapshot).font(.callout).foregroundStyle(.secondary)
              }
            }
            .help("\(row.title)\n\(row.snapshot)")
          }
          .width(min: 132, ideal: 148)
          if !compact {
            TableColumn("Snapshot", value: \.snapshot) { row in
              Text(row.snapshot).help(row.snapshot)
            }
            .width(min: 150, ideal: 165)
          }
          TableColumn(
            compact ? "Size" : "Reported Size", value: \.self,
            comparator: KeyPathComparator(\ModelRow.reportedBytes)
          ) { row in
            Text(row.reportedSize ?? "—")
              .monospacedDigit()
              .frame(maxWidth: .infinity, alignment: .trailing)
              .accessibilityLabel(row.reportedSize ?? "Not available")
          }
          .width(min: 66, ideal: compact ? 68 : 96, max: 140)
          TableColumn("Removal", value: \.policy)
            .width(min: 72, ideal: 75, max: 120)
        }
        // AppKit caches row heights and column widths across layout changes
        .id(compact)
        .tableStyle(.inset(alternatesRowBackgrounds: true))
        .frame(height: compact ? 256 : 172)
        .onGeometryChange(for: Bool.self) {
          $0.size.width < 630
        } action: {
          compact = $0
        }
        .accessibilityLabel("Model snapshots")
        Text(
          "Pared can remove a set when every known feature that uses it is off. Sizes reflect the last check, not free space or download progress."
        )
        .font(.callout).foregroundStyle(.secondary)
        if let asset = store.selectedModel,
          modelRows.contains(where: { $0.id == asset })
        {
          ModelSnapshotDetail(store: store, asset: asset)
        }
      }
      SettingsGroup {
        DisclosureGroup("Download models again", isExpanded: $showsDownloads) {
          VStack(alignment: .leading, spacing: 14) {
            Text(
              "Turn on the feature, save, then install the updated profile. Once Apple accepts a request, models download in the background."
            )
            .foregroundStyle(.secondary)
            DownloadFeatures(store: store, allowsEnabling: false)
            Text("If Pared can’t request a download, turn on the feature in its Apple app.")
              .font(.caption).foregroundStyle(.secondary)
          }
          .padding(8).frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      DiagnosticsDisclosure(text: store.lastDiagnostics)
    }
  }
}

private struct ModelRow: Identifiable {
  let id: String
  let title: String
  let snapshot: String
  let reportedBytes: Int64?
  let policy: String

  var reportedSize: String? {
    reportedBytes.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
  }
}

private struct ModelSnapshotDetail: View {
  let store: GUIStore
  let asset: String

  private var status: ModelStatus? {
    store.modelStatuses[asset]
  }

  private var retainedConsumers: [FeaturePresentation] {
    (store.catalog?.consumers(of: asset) ?? [])
      .filter { store.policy.state($0) != .disabled }
      .map(store.presentation)
  }

  var body: some View {
    SettingsGroup {
      HStack(alignment: .firstTextBaseline) {
        Text(store.modelTitle(asset)).font(.headline)
          .accessibilityAddTraits(.isHeader)
        Spacer()
        Label(
          !store.policyExists
            ? "Policy not saved" : store.cleanupTargets.contains(asset) ? "Eligible" : "Retained",
          systemImage: store.policyExists && store.cleanupTargets.contains(asset)
            ? "minus.circle" : "shield"
        )
        .font(.callout).foregroundStyle(.secondary)
      }
      ValueRow(title: "Snapshot", value: status?.summary ?? "Not checked yet")
      if let snapshot = status?.localSnapshot {
        ValueRow(
          title: "Reported filesystem size",
          value: ByteCountFormatter.string(
            fromByteCount: snapshot.downloadedFilesystemBytes, countStyle: .file))
      }
      if let directories = status?.payloadDirectories {
        ValueRow(title: "Local asset directories", value: String(directories.count))
      }
      if store.policyExists && !retainedConsumers.isEmpty {
        Text(
          "Retained for: "
            + retainedConsumers.map {
              "\($0.title) (\(store.policy.state($0.id).title.lowercased()))"
            }.joined(separator: ", ")
        )
        .font(.caption).foregroundStyle(.secondary)
      }
      if status?.queryError != nil {
        Label(
          "Download snapshot unavailable from Apple.", systemImage: "exclamationmark.triangle"
        )
        .font(.caption).foregroundStyle(.secondary)
      }
      if status?.inventoryError != nil {
        Label(
          "Pared couldn’t inspect local asset folders.", systemImage: "folder.badge.questionmark"
        )
        .font(.caption).foregroundStyle(.secondary)
      }
      DisclosureGroup("Asset Details") {
        Text(asset).font(.caption.monospaced()).textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
        if let error = status?.queryError {
          Text("Snapshot error").fontWeight(.medium).padding(.top, 8)
          Text(error).font(.caption.monospaced()).textSelection(.enabled)
        }
        if let error = status?.inventoryError {
          Text("Folder inventory error").fontWeight(.medium).padding(.top, 8)
          Text(error).font(.caption.monospaced()).textSelection(.enabled)
        }
        if let directories = status?.payloadDirectories, !directories.isEmpty {
          Text(directories.joined(separator: "\n"))
            .font(.caption.monospaced()).textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .font(.callout)
    }
  }
}

struct ModelCleanupOffer: Identifiable {
  let id = UUID()
  let plan: ModelCleanupPlan
  var targets: [String] { plan.targets }
}

struct CleanupReview: View {
  @Bindable var store: GUIStore
  let review: ModelCleanupOffer

  var body: some View {
    ReviewSheet(
      title: review.targets.isEmpty ? "No Supported Models to Remove" : "Remove These Models?",
      description: "Every known feature that uses these models is Off in your saved choices.",
      symbol: "internaldrive"
    ) {
      if !review.targets.isEmpty {
        SettingsGroup(spacing: 10) {
          ForEach(review.targets, id: \.self) { asset in
            Label(store.modelTitle(asset), systemImage: "cube")
          }
        }
      }
      if !review.plan.skipped.isEmpty {
        VStack(alignment: .leading, spacing: 10) {
          Text("Skipped — model mapping unavailable").font(.headline)
          ForEach(review.plan.skipped, id: \.name) { asset in
            VStack(alignment: .leading, spacing: 4) {
              Label(store.modelTitle(asset.name), systemImage: "exclamationmark.triangle")
              Text(asset.reason).font(.caption).foregroundStyle(.secondary)
            }
          }
          Text("Pared keeps these sets. Only the supported sets above can be removed.")
            .font(.callout).foregroundStyle(.secondary)
        }
      }
      Text(
        "Pared asks macOS to remove these files. macOS may keep files in use. To use these features again, download any removed models."
      )
      .foregroundStyle(.secondary)
      Text("Canceling keeps your saved choices.")
        .font(.caption).foregroundStyle(.secondary)
      if store.profileStatus?.installed != true || store.profileNeedsReplacement {
        Label(
          "Install the updated profile to apply supported controls. macOS may still redownload models.",
          systemImage: "doc.badge.gearshape"
        )
        .font(.callout).foregroundStyle(.secondary)
      }
    } actions: {
      Button("Cancel") { store.review = nil }
        .keyboardShortcut(.cancelAction)
      Spacer()
      Button("Remove Models", role: .destructive, action: store.removeReviewedModels)
        .disabled(!store.canUseSavedPolicy || review.targets.isEmpty)
    }
    .interactiveDismissDisabled(store.working)
  }
}
