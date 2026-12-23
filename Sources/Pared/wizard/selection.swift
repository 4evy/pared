import Algorithms
import Foundation
import Noora
import enum TerminalANSI.ANSIString

// Keep letters available during search, including j and k
// which Noora's multi-choice prompt otherwise reserves for navigation
func wizardSelectFeatures(options: [FeaturePresentation], ui: Noora) -> [String] {
  let terminal = WizardTerminal()
  let renderer = WizardRenderer()
  let output = StandardOutputPipeline()
  var selected = Set<String>()
  var searching = false
  var current = 0
  var filtered = options
  var query = "" {
    didSet {
      current = 0
      filtered = query.isEmpty
        ? options : options.filter { $0.wizardTitle.localizedCaseInsensitiveContains(query) }
    }
  }

  func render() {
    let width = WizardStyle.contentWidth
    let header =
      [
        "◉ Choose features",
        "\(selected.count) selected across all searches",
      ] + (searching ? ["Search: \(query)"] : [])
    let footer =
      searching
      ? "↑/↓ move · Space select · Esc clear · Enter review"
      : "↑/↓ move · Space select · / search · Enter review"
    func rows(_ line: String) -> Int {
      if line.utf8.count <= width { return 1 }
      return 1 + ANSIString.wrapping(line, width: width).utf8.count { $0 == 0x0A }
    }
    let overhead = header.reduce(rows(footer)) { $0 + rows($1) }
    // Budget wrapped option rows as well as the panel and trailing newline
    let optionRows = filtered.lazy.map {
      rows("  ❯ ◉ " + $0.wizardTitle)
    }.max() ?? 1
    let count = max(1, ((terminal.size()?.rows ?? 21) - overhead) / optionRows)
    let start = max(0, min(current - count / 2, filtered.count - count))
    let visible = filtered.dropFirst(start).prefix(count)
    var lines = header.map { TerminalText(stringLiteral: $0) }
    if filtered.isEmpty {
      lines.append("No matches. Press Esc to clear the search.")
    } else {
      for (index, option) in visible.indexed() {
        let marker = selected.contains(option.id) ? "◉" : "○"
        let focused = index == current
        let label = "\(focused ? "❯" : " ") \(marker) \(option.wizardTitle)"
        lines.append(focused ? "  \(.primary(label))" : "  \(label)")
      }
    }
    lines.append("\(.muted(footer))")
    renderer.render(lines.map(ui.format).joined(separator: "\n"), standardPipeline: output)
  }

  terminal.withoutCursor {
    terminal.inRawMode {
      render()
      KeyStrokeListener().listen(terminal: terminal) { key in
        switch key {
        case .returnKey: return .abort
        case .printable(" "):
          if filtered.indices.contains(current) {
            let name = filtered[current].id
            if selected.remove(name) == nil { selected.insert(name) }
          }
        case .printable(let character) where searching:
          query.append(character)
        case .backspace, .delete:
          if searching && !query.isEmpty { query.removeLast() }
        case .escape:
          searching = false
          query = ""
        case .printable("/"):
          searching = true
        case .upArrowKey, .printable("k"):
          if !filtered.isEmpty { current = (current + filtered.count - 1) % filtered.count }
        case .downArrowKey, .printable("j"):
          if !filtered.isEmpty { current = (current + 1) % filtered.count }
        default: break
        }
        render()
        return .continue
      }
    }
  }
  renderer.render("✔ Choose features: \(selected.count) selected", standardPipeline: output)
  return selected.sorted()
}
