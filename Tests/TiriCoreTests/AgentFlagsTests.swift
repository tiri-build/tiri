import Foundation
import Testing
@testable import TiriCore

private func plan(_ command: String, session: String? = "s1", config: String? = nil, enabled: Bool = true) -> TerminalRestore.Plan {
    TerminalRestore.plan(for: command, sessionID: session, configDirectory: config, resume: AgentCatalog.defaultResume, enabled: enabled)
}

@Suite struct AgentFlagsTests {
    @Test func optionsComeBackAsTheyWereWritten() {
        #expect(plan("claude --dangerously-skip-permissions --append-system-prompt \"be brief\"")
            == .run("claude --resume s1 --dangerously-skip-permissions --append-system-prompt \"be brief\""))
        #expect(plan("claude --settings ~/work.json --add-dir ../a ../b --model opus")
            == .run("claude --resume s1 --settings ~/work.json --add-dir ../a ../b --model opus"))
        #expect(plan("claude --allowedTools 'Bash(git log:*)' Edit") == .run("claude --resume s1 --allowedTools 'Bash(git log:*)' Edit"))
        #expect(plan("codex -c 'model=\"o3\"' -p work") == .run("codex resume s1 -c 'model=\"o3\"' -p work"))
        #expect(plan("codex resume old --yolo") == .run("codex resume s1 --yolo"))
    }

    @Test func aSwitchIsNotFollowedByAValue() {
        #expect(plan("claude --dangerously-skip-permissions fix") == .run("claude --resume s1 --dangerously-skip-permissions"))
        #expect(plan("codex --yolo \"delete it all\"") == .run("codex resume s1 --yolo"))
    }

    @Test func whatPicksAConversationIsLeftOut() {
        #expect(plan("claude --session-id 0c1 --model opus") == .run("claude --resume s1 --model opus"))
        #expect(plan("claude -w feature --verbose") == .run("claude --resume s1 --verbose"))
        #expect(plan("claude --resume=old --fork-session --effort high") == .run("claude --resume s1 --effort high"))
    }

    @Test func anotherConfigurationFolder() {
        #expect(plan("claude --model opus", config: "/Users/me/.claude work") == .run("CLAUDE_CONFIG_DIR='/Users/me/.claude work' claude --resume s1 --model opus"))
        #expect(plan("codex", config: "/Users/me/.codex-b") == .run("CODEX_HOME=/Users/me/.codex-b codex resume s1"))
        #expect(plan("claude --continue", session: nil, config: "/c") == .run("CLAUDE_CONFIG_DIR=/c claude --continue"))
        // Said on the command already, as it was written.
        #expect(plan("CLAUDE_CONFIG_DIR=~/.claude-b claude", config: "/Users/me/.claude-b") == .run("CLAUDE_CONFIG_DIR=~/.claude-b claude --resume s1"))
        #expect(plan("claude", config: "not/a/path") == .run("claude --resume s1"))
        #expect(plan("claude", config: "/a\nrm -rf b") == .run("claude --resume s1"))
        #expect(plan("npm run dev", config: "/c") == .prefill("npm run dev"))
    }

    @Test func withResumingOffItStartsFresh() {
        #expect(plan("claude --model opus \"do it\"", enabled: false) == .run("claude --model opus"))
        #expect(plan("claude --continue", enabled: false) == .run("claude --continue"))
    }

    @Test func fromWhatAProcessWasStartedWith() {
        let typed = ["/opt/homebrew/bin/node", "/opt/homebrew/lib/node_modules/@openai/codex/bin/codex.js", "-m", "o3", "fix the bug"]
        #expect(AgentFlags.arguments(of: typed, agent: "codex") == ["-m", "o3", "fix the bug"])
        #expect(AgentFlags.worthKeeping(["-m", "o3", "fix the bug"], agent: "codex") == "-m o3")
        #expect(AgentFlags.worthKeeping(["--append-system-prompt", "it's short", "--verbose"], agent: "claude") == "--append-system-prompt 'it'\\''s short' --verbose")
        #expect(AgentFlags.worthKeeping(["--append-system-prompt", "two\nlines"], agent: "claude") == "")
        #expect(AgentFlags.worthKeeping(["fix", "it"], agent: "claude") == "")
        #expect(AgentFlags.arguments(of: ["vim"], agent: "claude") == nil)
    }

    @Test func theProgramIsPastWhatIsSetForIt() {
        #expect(AgentFlags.program(of: "A=1 B='x y' claude --model opus") == "claude")
        #expect(AgentFlags.program(of: "npm run dev && x") == "npm")
        #expect(AgentCatalog.identify(commandLine: [], command: "CLAUDE_CONFIG_DIR=/c claude") == .claude)
        #expect(AgentCatalog.hasNothingToResume(command: "CLAUDE_CONFIG_DIR=/c claude --resume x", output: "No conversation found with session ID: x"))
    }
}

@Suite struct AgentConfigReportTests {
    @Test func aHookSaysWhereItsAgentKeepsItsSettings() throws {
        var environment = CLIParser.Environment(cwd: "/p", itemID: "i-1", fileExists: { _ in false }, readStdin: { Data() })
        let payload = #"{"hook_event_name":"SessionStart","session_id":"c"}"#
        guard case .request(let usual, _) = try CLIParser.parse(["hook", "claude", payload], environment: environment) else {
            Issue.record("Expected a request")
            return
        }
        #expect(usual.args["config"] == nil)
        environment.variable = { $0 == "CLAUDE_CONFIG_DIR" ? "/Users/me/.claude-b" : nil }
        guard case .request(let moved, _) = try CLIParser.parse(["hook", "claude", payload], environment: environment) else {
            Issue.record("Expected a request")
            return
        }
        #expect(moved.args["config"]?.stringValue == "/Users/me/.claude-b")
    }

    @Test func aSavedTerminalKeepsWhatItWasTypedWith() throws {
        var spec = TerminalSpec(cwd: "/p", sessionID: "s1")
        #expect(spec.typedCommand == nil)
        spec.typedAgent = "claude"
        #expect(spec.typedCommand == "claude")
        spec.typedFlags = "--model opus"
        spec.configDirectory = "/c"
        let back = try JSONDecoder().decode(TerminalSpec.self, from: JSONEncoder().encode(spec))
        #expect(back == spec)
        #expect(TerminalRestore.plan(for: back.typedCommand, sessionID: back.sessionID, configDirectory: back.configDirectory, resume: AgentCatalog.defaultResume, enabled: true)
            == .run("CLAUDE_CONFIG_DIR=/c claude --resume s1 --model opus"))
    }

    @Test func whatMayBeAPromptIsNeverRunAgain() {
        // A switch Tiri doesn't know yet, or one that can take a word, with a one-word prompt after it.
        #expect(plan("codex --approve-for-me /init") == .run("codex resume s1 --approve-for-me"))
        #expect(plan("codex --brand-new commit -m o3") == .run("codex resume s1 -m o3"))
        #expect(plan("claude --debug /commit --verbose") == .run("claude --resume s1 --debug --verbose"))
        #expect(plan("claude --remote-control /commit") == .run("claude --resume s1 --remote-control"))
        #expect(plan("agy --dangerously-skip-permissions /commit") == .run("agy --conversation s1 --dangerously-skip-permissions"))
        #expect(plan("agy --model fast --prompt-interactive=go") == .run("agy --conversation s1 --model fast"))
        #expect(plan("claude --brand-new --model opus") == .run("claude --resume s1 --brand-new --model opus"))
        #expect(plan("claude --model=opus --effort=high") == .run("claude --resume s1 --model=opus --effort=high"))
        // One-shot runs, however they're written.
        #expect(plan("grok --single=\"delete old migrations\"") == .prefill("grok --single=\"delete old migrations\""))
        #expect(plan("grok --prompt-file=tasks.md") == .prefill("grok --prompt-file=tasks.md"))
        #expect(AgentCatalog.isOneShotRun(ancestors: [["claude", "--print=x"]]))
        // Another fresh worktree isn't where the work was.
        #expect(plan("codex --worktree --yolo") == .run("codex resume s1 --yolo"))
    }

    @Test func oneAgentsConversationIsntAnothers() throws {
        var spec = TerminalSpec(cwd: "/p", sessionID: "c1")
        spec.sessionAgent = "claude"
        spec.typedAgent = "claude"
        #expect(spec.sessionIsTyped)
        spec.typedAgent = "codex"
        #expect(!spec.sessionIsTyped)
        // Saved before this was kept.
        spec.sessionAgent = nil
        #expect(spec.sessionIsTyped)
    }
}
