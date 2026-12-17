import Foundation

/// Text copied out of a terminal, without what only the screen needed. Programs pad lines with spaces to
/// paint them, and an agent sets everything it says two columns in, with a dot where a reply starts.
public enum TerminalCopy {
    private static let margin = 2
    private static let replyMarks: [Character] = ["⏺", "●", "•"]

    /// `fromAgent` takes the agent's margin off too. Anything indented beyond it, like code, stays so.
    public static func clean(_ text: String, fromAgent: Bool) -> String {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> Substring in
            var line = line
            while let last = line.last, last == " " || last == "\u{A0}" || last == "\t" || last == "\r" { line.removeLast() }
            return line
        }
        guard fromAgent else { return lines.joined(separator: "\n") }
        // A selection often starts partway along its first line, so only the others say where the margin is.
        // A dot sits in the margin itself, so its line is at the margin too.
        let others = lines.dropFirst().filter { !$0.isEmpty }
        let shared = min(others.map { startsWithMark($0) ? margin : indentation($0) }.min() ?? margin, margin)
        for index in lines.indices where !startsWithMark(lines[index]) {
            lines[index] = lines[index].dropFirst(min(indentation(lines[index]), shared))
        }
        if let first = lines.first, startsWithMark(first) { lines[0] = first.dropFirst(margin) }
        return lines.joined(separator: "\n")
    }

    private static func indentation(_ line: Substring) -> Int { line.prefix { $0 == " " }.count }

    private static func startsWithMark(_ line: Substring) -> Bool {
        guard let first = line.first, replyMarks.contains(first) else { return false }
        return line.dropFirst().first == " "
    }
}

extension Conversations {
    /// The last thing the agent said, as it wrote it: markdown, with nothing wrapped or indented for a screen.
    /// What it said before its last tool use was on the way there, and isn't the reply.
    public static func lastReply(of data: Data, agent: String) -> String? {
        var reply: [String] = []
        var ended = false
        forEachPiece(of: data, agent: agent, limit: .max) { piece in
            guard case .agent(let said) = piece else {
                ended = true
                return
            }
            let text = said.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            if ended { reply = [] }
            ended = false
            reply.append(text)
        }
        return reply.isEmpty ? nil : reply.joined(separator: "\n\n")
    }
}
