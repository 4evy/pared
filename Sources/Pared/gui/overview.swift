import Charts
import SwiftUI

struct OverviewPane: View {
  @Bindable var store: GUIStore
  @GUIState private var showsDownloads = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var preparingDownload: String? {
    guard store.loaded, store.policyExists, let name = store.downloadPreparation,
      store.policy.state(name) == .enabled
    else { return nil }
    return name
  }

  var body: some View {
    ScrollViewReader { proxy in
      GUIPage(spacing: 24, maximumWidth: 760) {
        HStack(spacing: 10) {
          AppMark()
          VStack(alignment: .leading, spacing: 4) {
            Text("Apple Intelligence").font(.title.bold()).accessibilityAddTraits(.isHeader)
            Text(summary).foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }
          Spacer(minLength: 0)
          GUIActionButton(store: store, action: .chooseFeatures)
            .controlSize(.large).buttonStyle(.borderedProminent).fixedSize()
          Menu {
            GUIActionButton(store: store, action: .quick(.turnOffAll))
              .disabled(allOff)
            GUIActionButton(store: store, action: .quick(.turnOffAndRemoveAll), role: .destructive)
          } label: {
            Label("More Feature Actions", systemImage: "ellipsis.circle")
          }
          .labelStyle(.iconOnly).font(.title2)
          .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
          .help("More feature actions")
        }
        if store.loaded {
          choiceSummary
          if let name = preparingDownload {
            downloadSetup(name).id("download-setup")
          }
          SettingsGroup(title: "On This Mac", spacing: 16) {
            if store.policyExists && store.featureStatuses.values.contains(where: \.hasMismatch) {
              ActionRow(
                title: "Settings Differences",
                description: "Some current preferences differ from your saved choices.",
                symbol: "arrow.triangle.2.circlepath", color: .orange
              ) {
                Button("Review Differences") { store.showFeatures(matching: .differences) }
              }
              Divider().padding(.leading, 44)
            }
            ActionRow(
              title: "Configuration Profile", description: store.profileSummary,
              symbol: "doc.badge.gearshape", color: .indigo
            ) {
              GUIActionButton(store: store, action: .show(.profile), title: "Setup Details")
              if preparingDownload == nil && store.policyExists
                && store.profileInstallationSuggested
              {
                GUIActionButton(store: store, action: .installProfile)
              }
            }
            Divider().padding(.leading, 44)
            ActionRow(
              title: "Model Files", description: store.removalSummary,
              symbol: "internaldrive", color: .blue
            ) {
              GUIActionButton(store: store, action: .show(.models), title: "Model Details")
              if store.policyExists && !store.cleanupTargets.isEmpty {
                GUIActionButton(store: store, action: .reviewRemoval, title: "Review Removal…")
                  .help(store.savedPolicyRequirement ?? "Review eligible models")
              }
            }
          }
          SettingsGroup {
            DisclosureGroup(isExpanded: $showsDownloads) {
              downloadChoices.padding(.top, 12)
            } label: {
              Label("Download Models by Feature", systemImage: "arrow.down.circle")
                .font(.headline)
            }
          }
        } else if store.policyError != nil {
          GUIActionButton(store: store, action: .openSettings)
        }
      }
      .onChange(of: preparingDownload) { _, name in
        if name != nil {
          withAnimation(reduceMotion ? nil : .default) {
            proxy.scrollTo("download-setup", anchor: .top)
          }
        }
      }
    }
  }

  private var summary: String {
    if store.policyError != nil { return "Open a valid settings file to continue." }
    if !store.loaded { return "Loading choices…" }
    if store.hasChanges { return "Feature counts include unsaved changes." }
    if !store.policyExists { return "All features start at Off. Save to apply these choices." }
    return "Check individual features for current Mac settings."
  }

  private var choiceSummary: some View {
    let choices = store.choiceCounts
    return SettingsGroup {
      HStack(spacing: 28) {
        Chart {
          ForEach(choices) { choice in
            ForEach(0..<choice.count, id: \.self) { _ in
              SectorMark(angle: .value("Features", 1), innerRadius: .ratio(0.78), angularInset: 1)
                .cornerRadius(3)
                .foregroundStyle(choice.state.color.gradient)
            }
          }
        }
        .frame(width: 144, height: 144)
        .overlay {
          VStack(spacing: 0) {
            Text(String(store.features.count)).font(.largeTitle.bold()).monospacedDigit()
            Text("Features").font(.callout).foregroundStyle(.secondary)
          }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(store.features.count) features")
        .accessibilityAddTraits(.isStaticText)
        .padding(.horizontal, 12)
        VStack(spacing: 0) {
          ForEach(choices) { choice in
            if choice.id != choices.first?.id { Divider() }
            Button {
              store.showFeatures(matching: .state(choice.state))
            } label: {
              HStack(spacing: 10) {
                Image(systemName: choice.state.symbol).font(.title3)
                  .foregroundStyle(choice.state.color).frame(width: 22)
                Text(choice.state.title).fontWeight(.medium)
                Spacer()
                Text(String(choice.count)).font(.title3.weight(.semibold)).monospacedDigit()
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
              }
              .frame(minHeight: 46).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show features set to \(choice.state.title)")
            .accessibilityValue(String(choice.count))
            .help("Show features set to \(choice.state.title)")
          }
        }
      }
      .padding(.vertical, 6)
    }
  }

  private var allOff: Bool {
    store.policyExists && !store.hasChanges
      && store.features.allSatisfy { store.policy.state($0.id) == .disabled }
  }

  private var downloadChoices: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("Once Apple accepts a request, models download in the background.")
        .font(.callout).foregroundStyle(.secondary)
      DownloadFeatures(store: store)
      if store.working || store.hasChanges || !store.loaded,
        let requirement = store.savedPolicyRequirement
      {
        Text(requirement).font(.caption).foregroundStyle(.secondary)
      }
      GUIActionButton(store: store, action: .show(.models), title: "See Model Details")
        .buttonStyle(.link).padding(.top, 8)
    }
  }

  private func downloadSetup(_ name: String) -> some View {
    SettingsGroup(spacing: 16) {
      Text("Get \(store.presentation(name).title) Ready")
        .font(.headline).accessibilityAddTraits(.isHeader)
      ActionRow(
        title: "Install the Updated Profile",
        description: "Finish installing in System Settings to allow downloads.",
        symbol: "1.circle"
      ) {
        GUIActionButton(store: store, action: .installProfile)
          .buttonStyle(.borderedProminent)
      }
      ActionRow(
        title: "Download the Models",
        description:
          "Return here after installation. Older Pared profiles can block downloads.",
        symbol: "2.circle"
      ) {
        GUIActionButton(
          store: store, action: .download(name), title: "Download Models")
      }
    }
  }
}

struct QuickActionReview: View {
  @Bindable var store: GUIStore
  let action: GUIQuickAction

  var body: some View {
    let copy = action.review(featureTitle: action.featureName.map { store.presentation($0).title })
    ReviewSheet(title: copy.title, description: copy.description, symbol: "switch.2") {
      Text(
        "Saving applies supported local settings. Install the updated profile in System Settings. Full restrictions on some features require device management."
      )
      .foregroundStyle(.secondary)
      if store.hasChanges {
        Text(copy.pendingChanges)
          .font(.callout)
      }
    } actions: {
      Button("Cancel") { store.review = nil }
        .keyboardShortcut(.cancelAction)
      Spacer()
      Button(copy.confirmTitle, action: store.confirmQuickAction)
        .disabled(!store.canEditChoices)
    }
  }

}
