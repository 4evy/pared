import Foundation
import Noora
import Synchronization
import enum TerminalANSI.ANSIControlCode
import enum TerminalANSI.ANSIString

enum WizardStyle {
  // The user's terminal theme supplies contrast for ordinary text; reserve the
  // accent for focus and changes
  static let theme = Theme(
    primary: "397CAD", secondary: "275A80", muted: "808080", accent: "B07919",
    danger: "C74848", success: "39835A", info: "397CAD",
    selectedRowText: "FFFFFF", selectedRowBackground: "275A80")

  static let content = Content(
    errorAlertTitle: "✖ Error", errorAlertRecommendedTitle: "Details",
    warningAlertTitle: "! Warning", warningAlertRecommendedTitle: "Details",
    successAlertTitle: "✔ Done", successAlertRecommendedTitle: "Next steps",
    infoAlertTitle: "i Pared", infoAlertRecommendedTitle: "Details",
    choicePromptFilterTitle: "Search",
    choicePromptInstructionWithoutFilter: "↑/↓ move · Enter choose",
    choicePromptInstructionWithFilter: "↑/↓ move · / search · Enter choose",
    choicePromptInstructionIsFiltering: "↑/↓ move · Esc clear · Enter choose",
    multipleChoicePromptFilterTitle: "Search",
    multipleChoicePromptErrorTitle: "Check your selection",
    multipleChoicePromptInstructionWithoutFilter: "↑/↓ move · Space select · Enter review",
    multipleChoicePromptInstructionWithFilter: "↑/↓ move · Space select · / search · Enter review",
    multipleChoicePromptInstructionIsFiltering:
      "↑/↓ move · Space select · Esc clear · Enter review",
    textPromptValidationErrorsTitle: "Check this path",
    yesOrNoChoicePromptInstruction: "←/→ choose · Enter confirm",
    yesOrNoChoicePromptPositiveText: YesNoAnswerContent(fullText: "Yes", character: "y"),
    yesOrNoChoicePromptNegativeText: YesNoAnswerContent(fullText: "No", character: "n"))

  static var contentWidth: Int {
    max(12, min(74, (Terminal(signalBehavior: .none).size()?.columns ?? 80) - 4))
  }

  static func wrap(_ text: String, width: Int) -> [String] {
    guard Terminal.isColored() else {
      return ANSIString.wrapping(ANSIString.strippingANSISequences(text), width: width)
        .components(separatedBy: "\n")
    }
    // TerminalANSI carries styles across soft breaks. Close and reopen them
    // around the panel padding and borders, but never across explicit breaks
    let reset = ANSIControlCode.setGraphicsRendition([.reset]).ansiCommand.message
    var result: [String] = []
    for source in text.components(separatedBy: "\n") {
      let wrapped = ANSIString.wrapping(source, width: width)
      guard wrapped.contains("\n") else {
        result.append(wrapped + reset)
        continue
      }
      var styles = ""
      for line in wrapped.split(separator: "\n", omittingEmptySubsequences: false) {
        result.append(styles + line + reset)
        for match in line.matches(of: #/\x1B\[[0-9;]*m/#) {
          if match.output == reset { styles = "" } else { styles += match.output }
        }
      }
    }
    return result
  }
}

// Tell Noora how much room remains inside the panel, so its scrolling keeps
// the current option visible rather than filling the physical terminal
struct WizardTerminal: Terminaling {
  private let base = Terminal()
  var isInteractive: Bool { base.isInteractive }
  var isColored: Bool { base.isColored }
  var signalBehavior: SignalBehavior { base.signalBehavior }
  func withoutCursor(_ body: () throws -> Void) rethrows { try base.withoutCursor(body) }
  func inRawMode(_ body: @escaping () throws -> Void) rethrows { try base.inRawMode(body) }
  func readRawCharacter() -> Int32? { base.readRawCharacter() }
  func readCharacter() -> Character? { base.readCharacter() }
  func readRawCharacterNonBlocking() -> Int32? { base.readRawCharacterNonBlocking() }
  func readCharacterNonBlocking() -> Character? { base.readCharacterNonBlocking() }
  func size() -> TerminalSize? {
    base.size().map { TerminalSize(rows: max(1, $0.rows - 3), columns: WizardStyle.contentWidth) }
  }
}

// Clear physical rows, including wrapping, rather than Noora's logical lines
final class WizardRenderer: Rendering {
  private let previousLines = Mutex<[String]>([])
  private let terminal = Terminal(signalBehavior: .none)

  func render(_ input: String, standardPipeline: StandardPipelining) {
    previousLines.withLock { previousLines in
      let columns = max(1, terminal.size()?.columns ?? 80)
      let rows = previousLines.reduce(0) { count, line in
        count + max(1, (ANSIString.terminalDisplayWidth(line) + columns - 1) / columns)
      }
      if rows > 0 {
        let clear = ANSIControlCode.clearLine.ansiCommand.message
        let up = ANSIControlCode.moveCursorUp(n: 1).ansiCommand.message
        standardPipeline.write(
          content: String(repeating: clear + up, count: rows) + clear
            + ANSIControlCode.moveCursorToColumn(n: 1).ansiCommand.message)
      }
      let width = WizardStyle.contentWidth
      // Noora sets a background for the selected Yes/No answer; supply its text
      // color too, so it stays readable on both light and dark terminal themes
      let source = input.trimmingCharacters(in: .newlines).replacing(
        #/\x1B\[(?:48;2;\d+;\d+;\d+|48;5;\d+)m/#
      ) { "\($0.output)\u{1B}[38;2;255;255;255m" }
      let lines: [String]
      if source.contains("\n") {
        let edge: TerminalText = "\(.muted(String(repeating: "─", count: width + 2)))"
        let side: TerminalText = "\(.muted("│"))"
        let horizontal = edge.formatted(theme: WizardStyle.theme, terminal: terminal)
        let vertical = side.formatted(theme: WizardStyle.theme, terminal: terminal)
        let focused = source.components(separatedBy: "\n").map { line in
          if line.contains("❯") {
            let text: TerminalText = "\(.primary(ANSIString.strippingANSISequences(line)))"
            return text.formatted(theme: WizardStyle.theme, terminal: terminal)
          }
          return line
        }.joined(separator: "\n")
        let content = WizardStyle.wrap(focused, width: width).map { line in
          let padding = String(
            repeating: " ", count: max(0, width - ANSIString.terminalDisplayWidth(line)))
          return "\(vertical) \(line)\(padding) \(vertical)"
        }
        lines = ["╭\(horizontal)╮"] + content + ["╰\(horizontal)╯"]
      } else {
        lines = WizardStyle.wrap(source, width: width + 4)
      }
      for line in lines { standardPipeline.write(content: line + "\n") }
      previousLines = lines
    }
  }
}
