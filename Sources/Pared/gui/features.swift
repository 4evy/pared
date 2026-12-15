import SwiftUI

struct FeaturesPane: View {
  @Bindable var store: GUIStore
  @FocusState private var searchFocused: Bool
  @GUIState private var searchPresented = false
  @GUIState private var showsCompactDetail = false

  private var filtered: [FeaturePresentation] {
    store.filteredFeatures
  }

  var body: some View {
    GeometryReader { geometry in
      Group {
        if filtered.isEmpty {
          featureList(compact: true)
        } else if geometry.size.width >= 660 {
          HSplitView {
            featureList().frame(minWidth: 280, idealWidth: 320, maxWidth: 390)
            featureDetail.frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
          }
        } else if showsCompactDetail, store.selectedFeature != nil {
          VStack(spacing: 0) {
            HStack {
              Button("Features", systemImage: "chevron.left") { showsCompactDetail = false }
                .help("Back to Features")
              Spacer()
            }
            .padding(12)
            Divider()
            featureDetail
          }
        } else {
          featureList(compact: true)
        }
      }
      .onChange(of: geometry.size.width >= 660) { wasWide, isWide in
        if wasWide && !isWide { showsCompactDetail = store.selectedFeature != nil }
      }
    }
    .searchable(text: $store.search, isPresented: $searchPresented, prompt: "Search features")
    .searchFocused($searchFocused)
    .searchPresentationToolbarBehavior(.avoidHidingContent)
    .onChange(of: store.searchRequested) { _, requested in
      if requested { focusSearch() }
    }
    .onChange(of: store.search) { _, _ in showsCompactDetail = false }
    .onChange(of: store.featureFilter) { _, _ in showsCompactDetail = false }
    .onChange(of: filtered.map(\.id)) { store.selectVisibleFeature() }
    .onAppear {
      store.selectVisibleFeature()
      if store.searchRequested { focusSearch() }
    }
  }

  private func focusSearch() {
    showsCompactDetail = false
    searchPresented = true
    searchFocused = true
    store.searchRequested = false
  }

  @ViewBuilder
  private var featureDetail: some View {
    if let name = store.selectedFeature, let feature = store.catalog?.features[name] {
      FeatureDetail(store: store, name: name, feature: feature).id(name)
    } else {
      ContentUnavailableView("Select a Feature", systemImage: "switch.2")
    }
  }

  private func featureList(compact: Bool = false) -> some View {
    VStack(spacing: 0) {
      HStack {
        Picker("Show", selection: $store.featureFilter) {
          ForEach(GUIFeatureFilter.allCases) { filter in
            Text(filter.title).tag(filter)
          }
        }
        .pickerStyle(.menu).labelsHidden()
        .accessibilityLabel("Filter features")
        Spacer()
        Text(String(filtered.count)).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
          .accessibilityLabel(
            filtered.count == 1 ? "1 feature shown" : "\(filtered.count) features shown")
        Menu {
          Text("Set All Features")
          FeatureStateActions(store: store)
        } label: {
          Label("Set All Features", systemImage: "ellipsis.circle")
        }
        .labelStyle(.iconOnly).font(.title3)
        .menuIndicator(.hidden).menuStyle(.borderlessButton).fixedSize()
        .disabled(!store.canEditChoices)
        .help("Set all features, including hidden results")
      }
      .padding(12)
      Divider()
      List(
        selection: Binding(
          get: { compact && !showsCompactDetail ? nil : store.selectedFeature },
          set: {
            store.selectedFeature = $0
            showsCompactDetail = $0 != nil
          }
        )
      ) {
        ForEach(store.featureGroups) { group in
          Section(group.group.rawValue) {
            ForEach(group.features) { feature in
              FeatureListRow(store: store, feature: feature).tag(feature.id)
                .listRowSeparator(.hidden)
            }
          }
        }
      }
      .accessibilityLabel("Features")
      .overlay {
        if filtered.isEmpty {
          ContentUnavailableView {
            Label(
              store.featureFilter == .changes && store.search.isEmpty
                ? "No Unsaved Changes" : "No Matching Features",
              systemImage: store.featureFilter == .changes
                ? "checkmark.circle" : "magnifyingglass")
          } description: {
            Text("Try a different filter or search.")
          } actions: {
            Button("Show All Features") {
              store.search = ""
              store.featureFilter = .all
            }
          }
        }
      }
    }
  }
}

private struct FeatureListRow: View {
  let store: GUIStore
  let feature: FeaturePresentation

  private var state: FeatureState { store.draft.state(feature.id) }
  private var changed: Bool { state != store.policy.state(feature.id) }

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: feature.symbol).frame(width: 20).foregroundStyle(.secondary)
        .accessibilityHidden(true)
      Text(feature.title).lineLimit(2).help(feature.title)
      Spacer(minLength: 4)
      ChoiceLabel(state: state)
      if changed {
        Image(systemName: "pencil").font(.caption).accessibilityLabel("Unsaved change")
      }
    }
    .padding(.vertical, 6)
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(feature.title)
    .accessibilityValue(state.title + (changed ? ", unsaved change" : ""))
    .contextMenu { FeatureStateActions(store: store, feature: feature.id) }
  }
}

private struct FeatureDetail: View {
  @Bindable var store: GUIStore
  let name: String
  let feature: Feature

  private var presentation: FeaturePresentation { store.presentation(name) }
  private var status: FeatureStatus? { store.featureStatuses[name] }
  private var hasProfileControls: Bool { store.catalog?.hasProfileControls(feature) == true }
  private var requiresDeviceManagement: Bool {
    !feature.declarations.isEmpty && !hasProfileControls
  }

  var body: some View {
    GUIPage(padding: 24, maximumWidth: 700) {
      PageHeading(
        title: presentation.title,
        description: feature.description == presentation.title ? "" : feature.description,
        symbol: presentation.symbol)
      SettingsGroup {
        Picker(
          "Feature state",
          selection: Binding(
            get: { store.draft.state(name) },
            set: { store.setFeature(name, to: $0) }
          )
        ) {
          ForEach(FeatureState.allCases, id: \.self) { state in
            Text(state.title).tag(state)
          }
        }
        .pickerStyle(.segmented).labelsHidden().controlSize(.large)
        .accessibilityLabel("Your choice for \(presentation.title)")
        .disabled(!store.canEditChoices)
        Text(store.draft.state(name).detail).font(.callout).foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        if !store.policyExists {
          Text("Save to apply this choice.")
            .font(.callout).foregroundStyle(.secondary)
        } else if store.draft.state(name) != store.policy.state(name) {
          Label(
            "Saved choice: \(store.policy.state(name).title)",
            systemImage: "pencil"
          )
          .font(.caption).foregroundStyle(.secondary)
        }
      }
      if feature.modelAvailabilityOnly {
        InlineMessage(
          title: "Model availability only",
          message:
            "This choice affects which models Pared keeps, not the settings in Apple’s app.",
          symbol: "cube"
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
      } else if hasProfileControls || requiresDeviceManagement {
        VStack(alignment: .leading, spacing: 8) {
          Label(
            requiresDeviceManagement ? "Requires device management" : "Applies through a profile",
            systemImage: "doc.badge.gearshape"
          )
          .font(.callout.weight(.medium))
          Text(
            requiresDeviceManagement
              ? "This restriction requires supervised MDM enrollment."
              : "Save, then install the updated profile in System Settings. Installation doesn’t guarantee enforcement."
          )
          .font(.callout).foregroundStyle(.secondary)
          GUIActionButton(store: store, action: .show(.profile), title: "Review Setup")
            .buttonStyle(.link)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      if let note = feature.display?.note {
        Text(note).font(.callout).foregroundStyle(.secondary)
      }
      if !feature.preferences.isEmpty {
        if store.policyExists, let status, status.hasMismatch {
          SettingsGroup(title: "Settings Difference") {
            if status.hasForcedMismatch {
              Text("A profile overrides your saved choice. Review the installed profile in System Settings.")
            } else {
              Text("Current preferences differ from your saved choice: \(status.desired.title).")
              if !store.readOnly {
                Button("Reapply Saved Choice") { store.reapply(name) }
                  .disabled(!store.canUseSavedPolicy)
                  .help(store.savedPolicyRequirement ?? "Apply this feature’s local preferences")
              }
            }
          }
        }
        FeaturePreferences(feature: feature, status: status, error: store.statusError)
      }
      if !feature.assetSets.isEmpty {
        SettingsGroup(title: "Models Used") {
          ForEach(feature.assetSets, id: \.self) { asset in
            Button {
              store.selectedModel = asset
              store.section = .models
            } label: {
              HStack {
                Text(store.modelTitle(asset)).fontWeight(.medium)
                Spacer()
                Text(store.modelStatuses[asset]?.summary ?? "Not checked yet")
                  .font(.callout).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
              }
              .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Show \(store.modelTitle(asset)) in Models")
          }
          Text("Pared keeps shared models for features set to On or App Default.")
            .font(.callout).foregroundStyle(.secondary)
        }
      }
      DiagnosticsDisclosure(text: store.lastDiagnostics)
    }
  }

}
