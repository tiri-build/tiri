import AppKit
import SwiftTerm
import TiriCore

/// A terminal's screen as the text that draws it again: what was printed, with its colors, and nothing that
/// moves the cursor or asks for anything. Lines the terminal broke to fit are put back together, so they fit
/// whatever width it has next time.
enum TerminalScreenText {
    nonisolated static func encode(_ rows: [TerminalContentRowSnapshot]) -> String {
        var rows = rows[...]
        while let last = rows.last, last.text.allSatisfy(\.isWhitespace) { rows.removeLast() }
        var text = ""
        // Nearly every cell looks like the one before it.
        var known: [Attribute: String] = [:]
        func look(_ attribute: Attribute) -> String {
            if let found = known[attribute] { return found }
            let made = style(attribute)
            known[attribute] = made
            return made
        }
        for (index, row) in rows.enumerated() {
            if index > 0, !row.isWrapped { text += "\r\n" }
            let continues = rows.dropFirst(index + 1).first?.isWrapped == true
            var cells = row.cells[...]
            if !continues {
                while let last = cells.last, isBlank(last.text), look(last.attribute) == plain { cells.removeLast() }
            }
            var current = plain
            var last: Attribute?
            for cell in cells where !(cell.width == 0 && isBlank(cell.text)) {
                if cell.attribute != last {
                    last = cell.attribute
                    let wanted = look(cell.attribute)
                    if wanted != current { text += wanted }
                    current = wanted
                }
                text += isBlank(cell.text) ? " " : cell.text
            }
            if current != plain { text += plain }
        }
        return text
    }

    private nonisolated static let plain = "\u{1B}[0m"

    private nonisolated static func isBlank(_ text: String) -> Bool { text.isEmpty || text == " " || text == "\u{0}" }

    private nonisolated static func style(_ attribute: Attribute) -> String {
        var codes = ["0"]
        let styles: [(CharacterStyle, String)] = [(.bold, "1"), (.dim, "2"), (.italic, "3"), (.underline, "4"), (.inverse, "7"), (.invisible, "8"), (.crossedOut, "9")]
        for (style, code) in styles where attribute.style.contains(style) { codes.append(code) }
        codes += color(attribute.fg, base: "38") + color(attribute.bg, base: "48")
        return "\u{1B}[" + codes.joined(separator: ";") + "m"
    }

    private nonisolated static func color(_ color: Attribute.Color, base: String) -> [String] {
        switch color {
        // The first sixteen are the theme's own, and bold brightens them only when they're asked for this way.
        case .ansi256(let code) where code < 16: [String((Int(base) ?? 38) - 8 + (code < 8 ? Int(code) : 60 + Int(code) - 8))]
        case .ansi256(let code): [base, "5", String(code)]
        case .trueColor(let red, let green, let blue): [base, "2", String(red), String(green), String(blue)]
        case .defaultColor, .defaultInvertedColor: []
        }
    }
}

extension TerminalController {
    /// Whether its screen is worth having after a reboot. An agent draws its conversation again itself, and a
    /// server keeps its own terminals going.
    private var keepsScreen: Bool { !isOnServer && isRunning && !isPluginTerminal && runningAgent == nil }

    /// Now, for when Tiri is about to go.
    func saveScreen() {
        guard keepsScreen, let rows = terminalView.terminalContentSnapshot(region: Self.savedRegion, buffer: .normal)?.rows else {
            if isRunning { SavedScreens.remove(itemID) }
            return
        }
        SavedScreens.write(TerminalScreenText.encode(rows), for: itemID)
    }

    /// Every few minutes while something new is being printed, and only in a quiet moment, for a Mac that
    /// loses power or stops without a word. Off the main thread: it reads thousands of cells.
    func saveScreenIfDue(quietFor: Double) {
        let now = ProcessClock.now()
        guard quietFor > 3_000, now - screenSavedAt > 180_000, now - quietFor > screenSavedAt else { return }
        screenSavedAt = now
        guard keepsScreen else { return SavedScreens.remove(itemID) }
        let view = terminalView, item = itemID
        Task.detached(priority: .utility) {
            guard let rows = view.terminalContentSnapshot(region: Self.savedRegion, buffer: .normal)?.rows else { return }
            SavedScreens.write(TerminalScreenText.encode(rows), for: item)
        }
    }

    private nonisolated static var savedRegion: TerminalContentRegion { .history(maximumScrollbackRows: SavedScreens.maximumRows) }

    /// What was here before the Mac restarted, above a line saying when that was. What runs now starts under it.
    func showSavedScreen(_ saved: (screen: String, at: Date)) {
        let when = saved.at.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(L10n.locale))
        terminalView.feed(text: saved.screen + "\u{1B}[0m\r\n\u{1B}[2m" + String(localized: "Restored from \(when)") + "\u{1B}[0m\r\n\r\n")
    }
}
