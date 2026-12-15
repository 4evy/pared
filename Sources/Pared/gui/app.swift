import AppKit
import SwiftUI

@MainActor
final class GUIAppDelegate: NSObject, NSApplicationDelegate {
  weak var store: GUIStore?

  func applicationDidFinishLaunching(_ notification: Notification) {
    // Load the current artwork explicitly for both app and CLI launches
    NSApplication.shared.applicationIconImage = AppMark.image
    NSApplication.shared.setActivationPolicy(.regular)
    NSApplication.shared.activate(ignoringOtherApps: true)
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if store?.busy == true {
      let alert = NSAlert()
      alert.messageText = "An operation is still running"
      alert.informativeText = "Wait for it to finish before quitting Pared."
      alert.addButton(withTitle: "Keep Open")
      alert.runModal()
      return .terminateCancel
    }
    return store?.confirmDiscardIfNeeded() == false ? .terminateCancel : .terminateNow
  }
}

struct ParedApp: App {
  @MainActor static var initialPolicyURL: URL?
  @NSApplicationDelegateAdaptor(GUIAppDelegate.self) private var delegate
  @GUIState private var store = GUIStore(policyURL: initialPolicyURL)
  @GUIState private var updates = GUIUpdater()

  var body: some Scene {
    Window("Pared", id: "main") {
      ParedWindow(store: store, updates: updates)
        .task {
          delegate.store = store
          if !store.loaded { store.refresh() }
          updates.start(store: store)
        }
    }
    .defaultSize(width: 1120, height: 760)
    .commands { GUICommands(store: store, updates: updates) }
  }
}

struct ParedWindow: View {
  @Bindable var store: GUIStore
  @Bindable var updates: GUIUpdater

  var body: some View {
    NavigationSplitView {
      List(selection: $store.section) {
        ForEach(GUISection.allCases) { section in
          Label(section.rawValue, systemImage: section.symbol)
            .tag(section)
        }
      }
      .navigationSplitViewColumnWidth(min: 160, ideal: 190, max: 240)
      .listStyle(.sidebar)
      .safeAreaInset(edge: .bottom) {
        Menu {
          Text(store.policyURL.path)
          ForEach(GUIAction.settings) { action in
            GUIActionButton(store: store, action: action)
          }
        } label: {
          Label(store.policyURL.lastPathComponent, systemImage: store.readOnly ? "lock" : "doc")
            .lineLimit(1).truncationMode(.middle)
        }
        .menuStyle(.borderlessButton)
        .accessibilityLabel("Settings File")
        .accessibilityValue(store.policyURL.lastPathComponent)
        .help(store.policyURL.path)
        .padding()
      }
    } detail: {
      VStack(spacing: 0) {
        if let error = store.policyError {
          InlineMessage(
            title: "Settings unavailable", message: error,
            symbol: "exclamationmark.triangle", isError: true)
        }
        if store.profileStatus?.hasLegacyDownloadPayload == true {
          HStack {
            InlineMessage(
              title: "Replace the old profile", message: ProfileInstallationStatus.legacyWarning,
              symbol: "exclamationmark.triangle", isError: true)
            if store.section != .profile {
              GUIActionButton(store: store, action: .show(.profile), title: "Review Setup")
            }
          }
          .padding(.trailing, 14)
        }
        if let notice = store.notice {
          HStack(spacing: 12) {
            InlineMessage(title: nil, message: notice, symbol: "info.circle")
            if let destination = store.noticeDestination, destination != store.section {
              GUIActionButton(store: store, action: .show(destination))
            }
            Button("Dismiss", systemImage: "xmark", action: store.dismissNotice)
              .labelStyle(.iconOnly).buttonStyle(.borderless).help("Dismiss message")
          }
          .padding(.trailing, 14)
        }
        if store.readOnly {
          InlineMessage(
            title: "Managed by Nix",
            message:
              "Edit programs.pared.features in Nix and rebuild. You can still inspect models and install this policy’s profile here.",
            symbol: "lock")
        }
        Group {
          switch store.section ?? .overview {
          case .overview: OverviewPane(store: store)
          case .features: FeaturesPane(store: store)
          case .models: ModelsPane(store: store)
          case .profile: ProfilePane(store: store)
          case .updates: UpdatesPane(updates: updates, store: store)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      .navigationTitle((store.section ?? .overview).rawValue)
      .navigationSubtitle(subtitle)
      .toolbar {
        if store.working {
          ToolbarItem {
            ProgressView().controlSize(.small).accessibilityLabel(store.activity)
          }
        }
        if store.hasChanges {
          ToolbarItem {
            Menu {
              GUIActionButton(store: store, action: .reviewChanges)
              if store.section == .features {
                GUIActionButton(store: store, action: .refresh)
              }
              Divider()
              GUIActionButton(store: store, action: .discard, role: .destructive)
            } label: {
              Label("Unsaved Changes", systemImage: "pencil.circle")
            }
            .help("Review or discard changes")
          }
        }
        if store.section != .updates && !(store.section == .features && store.hasChanges) {
          ToolbarItem {
            GUIActionButton(
              store: store, action: .refresh, title: "Refresh", symbol: "arrow.clockwise"
            )
            .labelStyle(.iconOnly).help("Refresh status (⌘R)")
          }
        }
        if store.hasChanges
          || (!store.policyExists && store.section != .updates && !store.readOnly && store.loaded)
        {
          ToolbarItem(placement: .primaryAction) {
            GUIActionButton(
              store: store, action: .save, title: store.section == .features ? "Save" : nil
            )
            .buttonStyle(.borderedProminent)
            .help("Save choices and apply local settings (⌘S)")
          }
        }
      }
    }
    .frame(minWidth: 720, minHeight: 540)
    .onChange(of: store.working) { _, _ in updates.resumeIfReady() }
    .onChange(of: store.hasChanges) { _, _ in updates.resumeIfReady() }
    .alert(item: $store.issue) { issue in
      Alert(
        title: Text(issue.title), message: Text(issue.message), dismissButton: .default(Text("OK")))
    }
    .sheet(item: $store.review) { review in
      GUIReviewView(store: store, review: review)
    }
  }

  private var subtitle: String {
    if store.working { return store.activity }
    if store.hasChanges {
      let count = store.changedNames.count
      return count == 1 ? "1 unsaved change" : "\(count) unsaved changes"
    }
    if store.section == .updates { return "" }
    return store.policyStateTitle
  }
}
