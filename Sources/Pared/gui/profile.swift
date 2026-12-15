import SwiftUI

extension GUIStore {
  var profileInstallationSuggested: Bool {
    profileNeedsReplacement || profileStatus?.hasLegacyDownloadPayload == true
      || profileStatus?.installed == false
  }

  var profileSummary: String {
    if profileError != nil { return "Installation status unknown" }
    guard let profileStatus else { return "Installation status not checked yet" }
    if profileStatus.hasLegacyDownloadPayload {
      return "Replace the old profile in System Settings."
    }
    if !profileStatus.installed { return "Not installed. Some controls require a profile." }
    if profileNeedsReplacement { return "Installed. Check that the profile includes your changes." }
    return "Installed"
  }
}

struct ProfilePane: View {
  let store: GUIStore

  var body: some View {
    GUIPage(maximumWidth: 740) {
      PageHeading(
        title: "Configuration Profile", description: store.profileSummary,
        symbol: "doc.badge.gearshape")
      if let status = store.profileStatus, !status.conflictingProfileIdentifiers.isEmpty {
        InlineMessage(
          title: "Another profile uses Pared’s identity",
          message: "Review it in System Settings before installing.\n"
            + status.conflictingProfileIdentifiers.joined(separator: "\n"),
          symbol: "exclamationmark.triangle", isError: true)
      }
      if let error = store.profileError {
        InlineMessage(title: nil, message: error, symbol: "questionmark.circle", isError: true)
      }
      SettingsGroup(title: "Installation", spacing: 16) {
        ActionRow(
          title: store.policyExists && !store.hasChanges
            ? "Feature choices saved" : "Save feature choices",
          description:
            "Saving applies local preferences and creates the profile. Model files stay on your Mac.",
          symbol: store.policyExists && !store.hasChanges ? "checkmark.circle.fill" : "1.circle",
          color: store.policyExists && !store.hasChanges ? .green : .secondary
        ) {
          GUIActionButton(
            store: store, action: .chooseFeatures,
            title: store.hasChanges ? "Edit Choices" : "Choose Features")
        }
        Divider().padding(.leading, 44)
        ActionRow(
          title: "Install in System Settings",
          description:
            "Replace the profile after each change, including switches to App Default.",
          symbol: "2.circle"
        ) {
          GUIActionButton(store: store, action: .installProfile)
            .buttonStyle(.borderedProminent)
          GUIActionButton(store: store, action: .exportProfile, title: "Export…")
        }
        if let requirement = store.savedPolicyRequirement {
          Text(requirement).font(.callout).foregroundStyle(.secondary).padding(.leading, 44)
        }
        Divider().padding(.leading, 44)
        ActionRow(
          title: "Check after installation",
          description: store.profileCheckedAt.map {
            "Last checked \($0.formatted(date: .abbreviated, time: .shortened))"
          }
            ?? "Refresh after installation.",
          symbol: "3.circle"
        ) {
          GUIActionButton(store: store, action: .refresh, title: "Check Again")
        }
      }
      Text(
        "Installation status doesn’t confirm that the profile matches your saved choices or that macOS enforces it."
      )
      .font(.callout).foregroundStyle(.secondary)
      DisclosureGroup("Advanced Details") {
        VStack(alignment: .leading, spacing: 8) {
          if let status = store.profileStatus, status.installed {
            Text("\(status.installedPayloadCount) profile payloads reported.")
          }
          Text(
            "Apple deprecated the old AI restrictions in macOS 26.4. Pared generates replacement declarations alongside your settings. They require supervised MDM enrollment. System Settings installs the profile with forced preferences, not the declarations."
          )
        }
        .font(.callout).foregroundStyle(.secondary).padding(.top, 8)
      }
      DiagnosticsDisclosure(text: store.lastDiagnostics)
    }
  }

}
