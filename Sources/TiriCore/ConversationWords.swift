import Foundation
import Markdown

/// The few words Tiri adds to a conversation it writes out. In the file they're English, for an agent
/// reading it and for `tiri conversations`; the page shows them in the language Tiri is in.
enum ConversationWords {
    static let onlyTheEnd = "This is a long one, so only its end is here."

    /// A block's HTML with Tiri's own words in it as the page shows them. What people and agents wrote stays.
    static func shown(_ html: String, of block: any Markup) -> String {
        guard let (english, shown) = words(in: block), let place = html.range(of: MarkdownRenderer.escapeText(english)) else { return html }
        return html.replacingCharacters(in: place, with: MarkdownRenderer.escapeText(shown))
    }

    private static func words(in block: any Markup) -> (english: String, shown: String)? {
        if let raw = (block as? HTMLBlock)?.rawHTML {
            guard let match = raw.prefixMatch(of: /<details><summary>(Pasted text, (\d+) lines?)<\/summary>/), let lines = Int(match.2) else { return nil }
            return (String(match.1), lines == 1 ? String(localized: "Pasted text, 1 line") : String(localized: "Pasted text, \(lines) lines"))
        }
        guard let paragraph = block as? Paragraph, paragraph.childCount == 1 else { return nil }
        if paragraph.plainText == "[Pasted text]" { return ("Pasted text", String(localized: "Pasted text")) }
        guard let note = (paragraph.child(at: 0) as? Emphasis)?.plainText else { return nil }
        if note == onlyTheEnd { return (note, String(localized: "This is a long one, so only its end is here.")) }
        // The colon is part of the words: a Chinese one is another character, and takes no space after it.
        if note.hasPrefix("Attached: ") { return ("Attached: ", String(localized: "Attached: ")) }
        return nil
    }
}
