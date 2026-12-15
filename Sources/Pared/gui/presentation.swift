import Foundation

extension FeatureState {
  private struct Presentation {
    let title: String
    let wizardTitle: String
    let symbol: String
    let bulkActionTitle: String
    let detail: String
  }

  private var presentation: Presentation {
    switch self {
    case .enabled:
      Presentation(
        title: "On", wizardTitle: "On", symbol: "checkmark.circle",
        bulkActionTitle: "Turn All On",
        detail: "Allow this feature and keep its models. Download models separately.")
    case .disabled:
      Presentation(
        title: "Off", wizardTitle: "Off", symbol: "minus.circle",
        bulkActionTitle: "Turn All Off",
        detail:
          "Turn off supported controls. You can remove shared models only when all known features that use them are off."
      )
    case .unmanaged:
      Presentation(
        title: "App Default", wizardTitle: "Leave alone", symbol: "circle.dashed",
        bulkActionTitle: "Use App Defaults",
        detail:
          "Stop overriding local settings. Install the updated profile to remove Pared’s managed controls. Previous values aren’t restored."
      )
    }
  }

  var title: String { presentation.title }
  var wizardTitle: String { presentation.wizardTitle }
  var symbol: String { presentation.symbol }
  var bulkActionTitle: String { presentation.bulkActionTitle }
  var detail: String { presentation.detail }
}

enum GUISection: String, CaseIterable, Identifiable {
  case overview = "Overview"
  case features = "Features"
  case models = "Models"
  case profile = "Setup"
  case updates = "Updates"

  var id: Self { self }

  var ordinal: Int { Self.allCases.firstIndex(of: self)! + 1 }

  var symbol: String {
    switch self {
    case .overview: "square.grid.2x2"
    case .features: "switch.2"
    case .models: "internaldrive"
    case .profile: "doc.badge.gearshape"
    case .updates: "arrow.down.circle"
    }
  }
}

enum GUIQuickAction: Identifiable, Hashable {
  case turnOffAll
  case turnOffAndRemoveAll
  case enableFeature(String)

  var id: String {
    switch self {
    case .turnOffAll: "off"
    case .turnOffAndRemoveAll: "off-and-remove"
    case .enableFeature(let name): "enable-\(name)"
    }
  }

  var featureName: String? {
    if case .enableFeature(let name) = self { name } else { nil }
  }

  var title: String {
    switch self {
    case .turnOffAll: "Turn Off All…"
    case .turnOffAndRemoveAll: "Turn Off & Review Removal…"
    case .enableFeature: "Get Models…"
    }
  }

  func review(featureTitle: String?) -> QuickActionPresentation {
    switch self {
    case .turnOffAll:
      QuickActionPresentation(
        title: "Turn Off All Features?",
        description:
          "Set every feature Pared manages to Off and save. Downloaded models stay on your Mac.",
        confirmTitle: "Turn Off All",
        pendingChanges: "This replaces all unsaved choices with Off.")
    case .turnOffAndRemoveAll:
      QuickActionPresentation(
        title: "Turn Off Features & Remove Models?",
        description:
          "Set every feature Pared manages to Off and save. Then review all supported model sets. This step removes no files.",
        confirmTitle: "Turn Off & Review Removal",
        pendingChanges: "This replaces all unsaved choices with Off.")
    case .enableFeature(let name):
      QuickActionPresentation(
        title: "Get \(featureTitle ?? name) Models?",
        description:
          "Turn on this feature without changing other choices. Then install the updated profile and request the models.",
        confirmTitle: "Enable & Continue",
        pendingChanges: "This also saves your other unsaved choices.")
    }
  }
}

struct QuickActionPresentation {
  let title: String
  let description: String
  let confirmTitle: String
  let pendingChanges: String
}

struct FeatureChoiceCount: Identifiable {
  let state: FeatureState
  let count: Int
  var id: FeatureState { state }
}

struct FeaturePresentationGroup: Identifiable {
  let group: FeatureGroup
  let features: [FeaturePresentation]
  var id: FeatureGroup { group }
}

enum GUIFeatureFilter: Hashable, CaseIterable, Identifiable {
  case all
  case state(FeatureState)
  case changes
  case differences

  static var allCases: [Self] {
    [.all] + FeatureState.allCases.map(Self.state) + [.changes, .differences]
  }

  var id: Self { self }

  var title: String {
    switch self {
    case .all: "All Features"
    case .state(let state): state.title
    case .changes: "Unsaved Changes"
    case .differences: "Settings Differences"
    }
  }

  func includes(_ name: String, draft: Policy, saved: Policy, status: FeatureStatus?) -> Bool {
    switch self {
    case .all: true
    case .state(let state): draft.state(name) == state
    case .changes: draft.state(name) != saved.state(name)
    case .differences: status?.hasMismatch == true
    }
  }
}
