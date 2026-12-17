import Foundation
import Testing
@testable import TiriCore

@Suite struct TerminalCopyTests {
    @Test func paddingAtTheEndOfLinesGoes() {
        #expect(TerminalCopy.clean("one   \n  two\t \n\nthree", fromAgent: false) == "one\n  two\n\nthree")
    }

    @Test func aReplyLosesItsDotAndMargin() {
        let said = "⏺ Here's the fix:   \n\n  func go() {\n      run()\n  }\n\n  That's it."
        #expect(TerminalCopy.clean(said, fromAgent: true) == "Here's the fix:\n\nfunc go() {\n    run()\n}\n\nThat's it.")
        #expect(TerminalCopy.clean("• Done.\n  Next.", fromAgent: true) == "Done.\nNext.")
    }

    @Test func aSelectionStartingPartwayAlongALine() {
        #expect(TerminalCopy.clean("the fix:\n  func go() {\n      run()", fromAgent: true) == "the fix:\nfunc go() {\n    run()")
        #expect(TerminalCopy.clean("  one\n  two", fromAgent: true) == "one\ntwo")
        #expect(TerminalCopy.clean("  one line", fromAgent: true) == "one line")
    }

    @Test func whatHasNoMarginStaysAsItIs() {
        #expect(TerminalCopy.clean("a:\n  b: 1\nc: 2", fromAgent: true) == "a:\n  b: 1\nc: 2")
        // Outside an agent, spaces at the start are the program's own.
        #expect(TerminalCopy.clean("  one\n  two", fromAgent: false) == "  one\n  two")
    }

    @Test func aLaterDotStaysAndDoesNotHideTheMargin() {
        #expect(TerminalCopy.clean("  before\n\n⏺ after\n  more", fromAgent: true) == "before\n\n⏺ after\nmore")
    }

    private func lines(_ objects: [[String: Any]]) -> Data {
        Data(objects.map { String(decoding: try! JSONSerialization.data(withJSONObject: $0), as: UTF8.self) }.joined(separator: "\n").utf8)
    }
    private func agent(_ content: [[String: Any]]) -> [String: Any] {
        ["type": "assistant", "message": ["role": "assistant", "content": content], "sessionId": "s"]
    }

    @Test func theLastReplyIsWhatCameAfterTheLastThingItDid() {
        let chat: [[String: Any]] = [
            ["type": "user", "message": ["role": "user", "content": "fix it"], "sessionId": "s"],
            agent([["type": "text", "text": "Looking."]]),
            agent([["type": "tool_use", "name": "Bash", "input": ["command": "ls"]]]),
            agent([["type": "text", "text": "Fixed:\n\n- **one**"]]),
        ]
        #expect(Conversations.lastReply(of: lines(chat), agent: "claude") == "Fixed:\n\n- **one**")
        // Asked again, with no answer yet: the last one is still the last one.
        let asked = chat + [["type": "user", "message": ["role": "user", "content": "and now?"], "sessionId": "s"]]
        #expect(Conversations.lastReply(of: lines(asked), agent: "claude") == "Fixed:\n\n- **one**")
        #expect(Conversations.lastReply(of: lines([chat[0]]), agent: "claude") == nil)
    }
}
