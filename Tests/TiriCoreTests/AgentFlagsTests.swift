import Foundation
import Testing
@testable import TiriCore

@Suite struct AgentFlagsTests {
    private func plan(_ command: String, session: String? = "s1", config: String? = nil, enabled: Bool = true) -> TerminalRestore.Plan {
        TerminalRestore.plan(for: command, sessionID: session, configDirectory: config, resume: AgentCatalog.defaultResume, enabled: enabled)
    }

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
}
