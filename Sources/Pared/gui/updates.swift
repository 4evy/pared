import Algorithms
import Foundation
import SwiftUI

/// App targets supply their updater without adding its runtime to the CLI
@MainActor
public protocol ParedUpdateControlling: AnyObject {
  var canCheckForUpdates: Bool { get }
  var automaticallyChecksForUpdates: Bool { get set }
  var automaticallyDownloadsUpdates: Bool { get set }
  var lastUpdateCheckDate: Date? { get }
  func start(
    readiness: @escaping @MainActor () -> Bool,
    stateChanged: @escaping @MainActor () -> Void
  ) throws
  func checkForUpdates()
  func resumeIfReady()
}

@MainActor
@Observable
final class GUIUpdater {
  private var controller: (any ParedUpdateControlling)?
  private var started = false
  private(set) var unavailableReason: String?
  private(set) var canCheck = false
  private(set) var automaticChecks = false
  private(set) var automaticDownloads = false
  private(set) var lastChecked: Date?

  var available: Bool { controller != nil }

  func canCheck(in store: GUIStore) -> Bool {
    canCheck && !store.working && !store.hasChanges
  }

  var version: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
      ?? "Development build"
  }

  func start(store: GUIStore) {
    guard !started else { return }
    started = true
    guard Bundle.main.bundleURL.pathExtension == "app",
      !Bundle.main.bundleURL.resolvingSymlinksInPath().path.hasPrefix("/nix/store/")
    else {
      unavailableReason = "Update Pared with your package manager or rebuild it."
      return
    }
    do {
      guard let loaded = ParedMain.updateController else {
        unavailableReason =
          "This build has no updater. Download the Finder app for in-app updates."
        return
      }
      try loaded.start(
        readiness: { [weak store] in
          guard let store else { return false }
          return !store.working && !store.hasChanges
        },
        stateChanged: { [weak self] in self?.refresh() })
      controller = loaded
      refresh()
    } catch {
      unavailableReason = "Updates unavailable: \(error.localizedDescription)"
    }
  }

  private func refresh() {
    guard let controller else { return }
    canCheck = controller.canCheckForUpdates
    automaticChecks = controller.automaticallyChecksForUpdates
    automaticDownloads = controller.automaticallyDownloadsUpdates
    lastChecked = controller.lastUpdateCheckDate
  }

  func check() { controller?.checkForUpdates() }
  func resumeIfReady() { controller?.resumeIfReady() }

  func setAutomaticChecks(_ enabled: Bool) {
    controller?.automaticallyChecksForUpdates = enabled
    refresh()
  }

  func setAutomaticDownloads(_ enabled: Bool) {
    controller?.automaticallyDownloadsUpdates = enabled
    refresh()
  }
}

struct UpdatesPane: View {
  @Bindable var updates: GUIUpdater
  @Bindable var store: GUIStore

  var body: some View {
    GUIPage(spacing: 24, maximumWidth: 740) {
      HStack(spacing: 12) {
        AppMark()
        VStack(alignment: .leading, spacing: 4) {
          Text("Pared \(updates.version)").font(.title.bold()).accessibilityAddTraits(.isHeader)
          if let checked = updates.lastChecked {
            Text("Last checked \(checked.formatted(date: .abbreviated, time: .shortened))")
              .font(.callout).foregroundStyle(.secondary)
          }
        }
        Spacer()
        if updates.available {
          CheckForUpdatesButton(updates: updates, store: store).controlSize(.large)
        }
      }
      SettingsGroup {
        if updates.available {
          // Swift 6.2.4 crashes on actor-isolated method references in
          // Binding
          Toggle(
            isOn: Binding(
              get: { updates.automaticChecks }, set: { updates.setAutomaticChecks($0) })
          ) {
            Text("Check for updates daily").frame(maxWidth: .infinity, alignment: .leading)
          }
          Divider()
          Toggle(
            isOn: Binding(
              get: { updates.automaticDownloads }, set: { updates.setAutomaticDownloads($0) })
          ) {
            Text("Download and install updates automatically")
              .frame(maxWidth: .infinity, alignment: .leading)
          }
          .disabled(!updates.automaticChecks)
          Text("Automatic updates install when you quit Pared.")
            .font(.callout).foregroundStyle(.secondary)
          if store.working || store.hasChanges {
            Text(
              "Before updating, wait for any operation to finish and save or discard changes."
            )
            .font(.callout).foregroundStyle(.secondary)
          }
        } else {
          Text(updates.unavailableReason ?? "Starting the updater…")
            .foregroundStyle(.secondary).textSelection(.enabled)
        }
      }
      .toggleStyle(.switch)
      Link(
        "Published Releases",
        destination: URL(string: "https://github.com/4evy/pared/releases")!)
      ChangelogView()
    }
  }
}

struct CheckForUpdatesButton: View {
  let updates: GUIUpdater
  let store: GUIStore

  var body: some View {
    Button("Check for Updates…") {
      if updates.canCheck(in: store) { updates.check() }
    }
    .disabled(!updates.canCheck(in: store))
  }
}

private struct ChangelogView: View {
  private let blocks: [ChangelogBlock] = {
    guard let url = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md"),
      let source = try? String(contentsOf: url, encoding: .utf8),
      let markdown = try? AttributedString(markdown: source)
    else { return [] }
    return markdown.runs[\.presentationIntent].compactMap { intent, range in
      guard let intent, let identity = intent.components.first?.identity else { return nil }
      let content = AttributedString(markdown[range])
      let headingLevel = intent.components.firstNonNil { component -> Int? in
        guard case .header(let level) = component.kind else { return nil }
        return level
      }
      if headingLevel == 1, String(content.characters) == "Changelog" { return nil }
      let ordinal = intent.components.firstNonNil { component -> Int? in
        guard case .listItem(let ordinal) = component.kind else { return nil }
        return ordinal
      }
      let marker = ordinal.map {
        intent.components.contains { $0.kind == .unorderedList } ? "•" : "\($0)."
      }
      return ChangelogBlock(
        id: identity, content: content, headingLevel: headingLevel, marker: marker)
    }
  }()

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Changelog").font(.title2.bold()).accessibilityAddTraits(.isHeader)
      Text("Unreleased entries describe development changes.")
        .font(.callout).foregroundStyle(.secondary)
      if blocks.isEmpty {
        Text("No changelog bundled with this build.").foregroundStyle(.secondary)
      }
      ForEach(blocks) { block in
        if block.headingLevel == 2 {
          Divider().padding(.top, 8)
          Text(block.content).font(.title3.bold())
            .accessibilityAddTraits(.isHeader)
        } else if block.headingLevel != nil {
          Text(block.content).font(.headline).padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
        } else if let marker = block.marker {
          HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(marker).accessibilityHidden(true)
            Text(block.content)
          }
        } else {
          Text(block.content)
        }
      }
      Link(
        "Full Changelog on GitHub",
        destination: URL(string: "https://github.com/4evy/pared/blob/master/CHANGELOG.md")!
      )
      .padding(.top, 8)
    }
    .textSelection(.enabled)
  }

}

private struct ChangelogBlock: Identifiable {
  let id: Int
  let content: AttributedString
  let headingLevel: Int?
  let marker: String?
}
