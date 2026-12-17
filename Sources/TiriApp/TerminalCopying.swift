import AppKit
import TiriCore

extension TiriTerminalView {
    /// What's selected, as it should read somewhere else.
    func copyClean() {
        guard let selected = getSelection(), !selected.isEmpty else { return }
        // A test copy keeps to a pasteboard of its own, so a check never touches what someone copied.
        let board = FileTreeController.pasteboard
        board.clearContents()
        board.setString(TerminalCopy.clean(selected, fromAgent: owner?.runningAgent != nil), forType: .string)
    }
}

extension AppModel {
    /// The last reply of the agent you were last looking at, from its conversation rather than its screen.
    func copyLastReply() {
        guard let session = lastLookedAtAgent() else {
            showToast(title: String(localized: "No agent is running"), detail: String(localized: "Start one from the + button, then try again."), symbol: "sparkles", tint: .secondary)
            return
        }
        let name = session.agent.title
        guard case .terminal(let spec) = session.item.content, let id = spec.sessionID else {
            showToast(title: String(localized: "Nothing to copy from \(name) yet"), detail: nil, symbol: "doc.on.doc", tint: .secondary)
            return
        }
        Task {
            guard let conversation = await loadConversations().first(where: { $0.session == id }), let data = await fullText(of: conversation),
                  let reply = await Task.detached(priority: .userInitiated, operation: { Conversations.lastReply(of: data, agent: conversation.agent) }).value else {
                showToast(title: String(localized: "Nothing to copy from \(name) yet"), detail: nil, symbol: "doc.on.doc", tint: .secondary)
                return
            }
            let board = FileTreeController.pasteboard
            board.clearContents()
            board.setString(reply, forType: .string)
            showToast(title: String(localized: "Copied \(name)'s last reply"), detail: AgentHookEvent.promptLine(reply)?.replacingOccurrences(of: "\\*\\*|`|^#+\\s", with: "", options: .regularExpression), symbol: "doc.on.doc", tint: .secondary)
        }
    }
}
