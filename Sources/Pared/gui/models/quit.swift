import SwiftUI

struct ModelQuitOffer: Identifiable {
  let id = UUID()
  let assets: [ModelAssetSet]
  let holders: [ModelHolder]
}

struct ModelQuitReview: View {
  @Bindable var store: GUIStore
  let review: ModelQuitOffer

  var body: some View {
    ReviewSheet(
      title: "Close Model Users and Retry?",
      description: "Review processes with the selected model files open.",
      symbol: "app"
    ) {
      if !review.holders.isEmpty {
        VStack(alignment: .leading, spacing: 12) {
          ForEach(review.holders) { holder in
            VStack(alignment: .leading, spacing: 4) {
              Text("\(holder.name) (PID \(holder.pid))").font(.headline)
              if let executable = holder.executable {
                Text(executable).font(.caption).textSelection(.enabled)
              }
              Text(holder.assetSets.map(store.modelTitle).joined(separator: ", "))
                .font(.caption).foregroundStyle(.secondary)
              if !holder.canForceQuit {
                Text("Process identity unavailable; cannot force quit").font(.caption)
              }
            }
          }
        }
      }
      if review.holders.isEmpty {
        Text(
          "No visible processes have these files open. Administrator access may reveal system services. An empty list doesn’t rule out locks."
        )
      }
      Text(
        "Save your work first. Force Quit stops listed apps and services without prompting. You may lose unsaved work or active requests. Open files alone don’t identify what blocked removal."
      )
      Text(
        "Force quitting other accounts’ processes requires administrator access. Pared rechecks for open files and retries removal once if none remain open. Permissions or locks may prevent verification."
      ).foregroundStyle(.secondary)
      Button("Inspect With Administrator Access", action: store.inspectModelHoldersAsAdministrator)
        .disabled(store.working)
    } actions: {
      Button("Cancel") { store.review = nil }
        .keyboardShortcut(.cancelAction)
        .disabled(store.working)
      Spacer()
      Button("Quit Normally") { store.quitReviewedModelApps() }
        .disabled(
          store.working || !review.holders.contains(where: \.canQuit))
      Button("Force Quit and Retry", role: .destructive) {
        store.quitReviewedModelApps(force: true)
      }
      .disabled(
        store.working || !review.holders.contains(where: \.canForceQuit))
    }
    .interactiveDismissDisabled(store.working)
  }
}
