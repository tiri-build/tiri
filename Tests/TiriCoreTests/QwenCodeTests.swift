import Foundation
import Testing
@testable import TiriCore

/// Qwen Code 1.0 is an agent Tiri knows: recognized in a terminal, resumed, heard from through its hooks, and
/// its past conversations listed and read from its own files. Everything quoted here is from a real run of
/// 1.0.0-preview.2, with only the folder's name changed.
@Suite struct QwenCodeTests {
    /// One real conversation, as it is in `~/.qwen/projects/-Users-r-work/<session>.jsonl`.
    static let transcript = [
        #"{"type":"workspace-directories","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","directories":["/Users/r/work"]}"#,
        #"{"type":"runtime-config","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","model":"token-plan/qwen4-max","reasoningEffort":null,"contextWindow":null,"generation":null,"timestamp":1798789022244}"#,
        #"{"type":"worktree-state","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","worktreeSession":null}"#,
        #"{"type":"user","uuid":"user:0ff7725d-58b5-4856-81a0-784d846a3848","timestamp":"2027-01-01T07:37:09.253Z","message":{"role":"user","content":"Run the shell command `echo tiri-test` and then create a file named note.txt containing the word hi. Reply with just OK."},"permissionMode":"default","origin":{"kind":"human"},"humanInput":{"text":"Run the shell command `echo tiri-test` and then create a file named note.txt containing the word hi. Reply with just OK.","mode":"prompt"},"parentUuid":null,"isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"active-leaf","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","leafUuid":"user:0ff7725d-58b5-4856-81a0-784d846a3848","explicit":false,"timestamp":1798789029355}"#,
        #"{"type":"attachment","attachment":{"type":"skill_listing","names":["mcp-config","remember"],"content":"- remember: Review auto-memory entries"},"uuid":"bf508b73-5a96-4f29-b7f2-1a4aef8de943","timestamp":"2027-01-01T07:37:09.457Z","parentUuid":"user:0ff7725d-58b5-4856-81a0-784d846a3848","isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"assistant","uuid":"6f1f6c0c-448a-4b50-acae-157e58e75a10","timestamp":"2027-01-01T07:37:11.982Z","message":{"id":"chatcmpl-790f950c-f66c-9428-9438-f9c287325510","type":"message","role":"assistant","model":"qwen4-max","stop_reason":null,"content":[{"type":"thinking","thinking":"Simple task: run echo, write a file, and reply OK.","signature":""}]},"parentUuid":"a7f6db8c-c4b4-4171-8a66-314387728cd2","isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"assistant","uuid":"1b4bf03e-33e9-4efc-b6df-4e601efc279f","timestamp":"2027-01-01T07:37:11.982Z","message":{"id":"chatcmpl-790f950c-f66c-9428-9438-f9c287325510","type":"message","role":"assistant","model":"qwen4-max","stop_reason":null,"content":[{"type":"tool_use","id":"call_55a18690d94045cf9538f3fa","name":"Bash","input":{"command":"echo tiri-test","description":"Echo test string"}}]},"parentUuid":"6f1f6c0c-448a-4b50-acae-157e58e75a10","isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"assistant","uuid":"bddafb61-9933-4c62-a920-bb648870e3fc","timestamp":"2027-01-01T07:37:11.982Z","message":{"id":"chatcmpl-790f950c-f66c-9428-9438-f9c287325510","type":"message","role":"assistant","model":"qwen4-max","stop_reason":"tool_use","content":[{"type":"tool_use","id":"call_2ce0d419567448aba81e400a","name":"Write","input":{"file_path":"/Users/r/work/note.txt","content":"hi"}}]},"parentUuid":"1b4bf03e-33e9-4efc-b6df-4e601efc279f","isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"ai-title","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","aiTitle":"Run command and create file"}"#,
        #"{"type":"user","uuid":"51a13ec6-fb44-4485-9f7f-728ae90680ec","timestamp":"2027-01-01T07:38:12.777Z","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"call_4437bb0016b246cdbfc7f6e5","content":"tiri-test"}]},"sourceToolAssistantUUID":"dbaed792-a349-408f-8936-b986a87d8fd7","toolUseResult":{"kind":"completed","stdout":"tiri-test","stderr":"","exitCode":0,"signal":null,"interrupted":false,"isImage":false,"noOutputExpected":false,"processStarted":true},"parentUuid":"dbaed792-a349-408f-8936-b986a87d8fd7","isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"user","uuid":"4640904d-1aa8-435a-aa7c-f0b97fb87b94","timestamp":"2027-01-01T07:38:12.881Z","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"call_998668fe4ecc40d08577cb52","content":"File created successfully at: /Users/r/work/note.txt The file state is current in your context; no need to read it back."}]},"sourceToolAssistantUUID":"07d76699-22e4-4c6b-a676-807041c07702","toolUseResult":{"success":true,"file_path":"/Users/r/work/note.txt","bytesWritten":2,"additions":0,"deletions":0},"parentUuid":"07d76699-22e4-4c6b-a676-807041c07702","isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"assistant","uuid":"e1bdb1b1-3f35-4ab5-aafb-407c0779155f","timestamp":"2027-01-01T07:38:13.957Z","message":{"id":"chatcmpl-ddf6ddd9-07ea-9e7f-8b50-152b13c00068","type":"message","role":"assistant","model":"qwen4-max","stop_reason":"end_turn","content":[{"type":"text","text":"OK","citations":null}]},"parentUuid":"4640904d-1aa8-435a-aa7c-f0b97fb87b94","isSidechain":false,"cwd":"/Users/r/work","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#,
        #"{"type":"last-prompt","sessionId":"4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66","lastPrompt":"Create a file named note.txt containing the word hi. Reply with just OK."}"#,
    ]
    static let session = "4e1d6f5a-b91e-4ba6-9b45-cff09e3dba66"

    @Test func isRecognized() {
        #expect(AgentCatalog.profile(executable: "qwen")?.title == "Qwen Code")
        #expect(AgentCatalog.identify(commandLine: ["qwen", "--model", "token-plan/qwen4-max"], command: nil)?.rawValue == "qwen")
        // The program itself is named after its version.
        #expect(AgentCatalog.identify(commandLine: ["/Users/r/.qwen/bin/qwen/qwen-1.0.0-preview.2"], command: nil)?.rawValue == "qwen")
        #expect(AgentCatalog.identify(commandLine: ["/bin/zsh"], command: "qwen --continue")?.rawValue == "qwen")
        #expect(AgentCatalog.identify(commandLine: ["/bin/zsh"], command: "qwendoline") == nil)
        #expect(AgentIdentity(rawValue: "qwen")?.title == "Qwen Code")
    }

    @Test func isOfferedWithTheOthers() throws {
        #expect(AgentCatalog.defaultPresets.contains(TerminalPreset(name: "Qwen Code", command: "qwen")))
        #expect(AgentCatalog.defaultResume["qwen"] == "qwen --continue")
        #expect(TiriSettings().terminalPresets.contains { $0.command == "qwen" })
        // Someone whose settings list the menu in full gets it once, like any agent added since.
        let adopted = AgentCatalog.adopting(into: [TerminalPreset(name: "Shell", command: ""), TerminalPreset(name: "Codex", command: "codex")],
                                            resume: ["codex": "codex resume --last"], known: ["claude", "codex", "grok", "agy"])
        #expect(adopted.presets.map(\.command) == ["", "codex", "qwen"])
        #expect(adopted.resume["qwen"] == "qwen --continue")
        #expect(adopted.known.contains("qwen"))
        let entry = try #require(AgentRoster.find("qwen code", in: AgentCatalog.defaultPresets))
        #expect(entry.agent?.rawValue == "qwen")
        #expect(entry.isEnabled)
    }

    @Test func comesBackToItsConversation() {
        func plan(_ command: String, session: String? = nil) -> TerminalRestore.Plan {
            TerminalRestore.plan(for: command, sessionID: session, resume: AgentCatalog.defaultResume, enabled: true)
        }
        #expect(plan("qwen", session: Self.session) == .run("qwen --resume \(Self.session)"))
        #expect(plan("qwen") == .run("qwen --continue"))
        #expect(plan("qwen -m token-plan/qwen4-max --dangerously-skip-permissions", session: "abc") == .run("qwen --resume abc -m token-plan/qwen4-max --dangerously-skip-permissions"))
        // A prompt isn't run again, and neither is what picked the conversation last time.
        #expect(plan("qwen \"delete everything\"", session: "abc") == .run("qwen --resume abc"))
        #expect(plan("qwen -i \"delete everything\" --resume old", session: "abc") == .run("qwen --resume abc"))
        #expect(plan("qwen -p hello") == .prefill("qwen -p hello"))
        #expect(plan("qwen mcp list") == .prefill("qwen mcp list"))
        // What it says itself when there's nothing to come back to, for each way of asking.
        #expect(AgentCatalog.hasNothingToResume(command: "qwen --continue", output: "No conversation found to continue"))
        #expect(AgentCatalog.hasNothingToResume(command: "qwen --resume abc", output: "Error resuming session: Invalid session identifier \"abc\".\n  Searched current project and same-repo worktrees:"))
        #expect(!AgentCatalog.hasNothingToResume(command: "qwen --resume abc", output: "Error resuming session: fetch failed"))
    }

    @Test func mentionsFilesItsOwnWay() {
        #expect(AgentIdentity(rawValue: "qwen")?.profile?.mention("src/a.ts", firstLine: 11, lastLine: 19) == "@src/a.ts#L12-20 ")
    }

    // MARK: Its past conversations

    @Test func itsConversationsAreLookedForWhereItKeepsThem() {
        let files = "\"${QWEN_CONFIG_DIR:-$HOME/.qwen}\"/projects/*/*.jsonl"
        #expect(Conversations.discoveryScript(limit: 10).contains("printf '\\036qwen\\n'; ls -t \(files) "))
        #expect(Conversations.searchScript(words: "x", limit: 5).contains(files))
        #expect(Conversations.searchScript(anyOf: ["x"], limit: 5).contains(files))
    }

    @Test func aRealConversationIsFoundListedAndSearched() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("tiri-qwen-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: base) }
        let folder = base + "/.qwen/projects/-Users-r-work"
        // Beside each conversation it keeps a folder of the same name, and one for a session nothing was said in.
        try FileManager.default.createDirectory(atPath: folder + "/" + Self.session, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(atPath: folder + "/b387fc54-912d-450b-90d7-3794b74569fd", withIntermediateDirectories: true)
        try "{}".write(toFile: folder + "/" + Self.session + "/state.json", atomically: true, encoding: .utf8)
        let file = folder + "/" + Self.session + ".jsonl"
        try (Self.transcript.joined(separator: "\n") + "\n").write(toFile: file, atomically: true, encoding: .utf8)
        func run(_ script: String) throws -> Data {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", script]
            process.environment = ["HOME": base, "PATH": "/usr/bin:/bin"]
            let output = Pipe()
            process.standardOutput = output
            try process.run()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return data
        }
        let found = Conversations.parseDiscovery(try run(Conversations.discoveryScript(limit: 10)))
        #expect(found.map(\.agent) == ["qwen"])
        #expect(found.first?.file == file)
        let listed = Conversations.parseListing(try run(Conversations.startsScript(found, maximumBytes: 48_000)))
        let summary = try #require(listed.first)
        #expect(listed.count == 1)
        #expect(summary.agent == "qwen")
        #expect(summary.title == "Run the shell command `echo tiri-test` and then create a file named note.txt containing the word hi. Reply with just OK.")
        #expect(summary.session == Self.session)
        #expect(summary.cwd == "/Users/r/work")
        #expect(summary.resumeCommand == "qwen --resume \(Self.session)")
        #expect(try run(Conversations.searchScript(words: "tiri-test", limit: 5)) == Data("qwen\t\(file)\n".utf8))
    }

    @Test func aRealConversationReadsAsWhatWasSaidAndDone() throws {
        let data = Data((Self.transcript.joined(separator: "\n") + "\n").utf8)
        let summary = try #require(Conversations.summary(agent: "qwen", file: "/Users/r/.qwen/projects/-Users-r-work/\(Self.session).jsonl",
                                                         date: Date(timeIntervalSince1970: 1_798_789_000), head: data))
        let page = Conversations.markdown(data, summary: summary)
        #expect(page.hasPrefix(Conversations.documentMark + "\n# Run the shell command `echo tiri-test`"))
        #expect(page.contains("*Qwen Code* · `/Users/r/work`"))
        #expect(page.contains("## You\n\nRun the shell command `echo tiri-test` and then create a file named note.txt"))
        #expect(page.contains("## Qwen Code\n\n" + Conversations.didMark + "\n- `Ran echo tiri-test`\n- `Wrote note.txt`\n\nOK"))
        // Its thinking, what tools printed, and its own notes to itself aren't the conversation.
        #expect(!page.contains("Simple task"))
        #expect(!page.contains("File created successfully"))
        #expect(!page.contains("auto-memory"))
        #expect(page.components(separatedBy: "## You").count == 2)
    }

    @Test func aPromptFromPrintModeReadsTheSame() throws {
        // `qwen -p` writes what was asked as parts, not as one string.
        let row = #"{"type":"user","timestamp":"2027-01-01T07:39:55.290Z","message":{"role":"user","content":[{"type":"text","text":"Reply with just OK"}]},"permissionMode":"default","origin":{"kind":"human"},"parentUuid":null,"isSidechain":false,"cwd":"/Users/r/work","sessionId":"ca6b153a-25b0-410b-b801-fcc3a9f1eeca","userType":"external","entrypoint":"cli","version":"1.0.0-preview.2","gitBranch":"HEAD"}"#
        let summary = try #require(Conversations.summary(agent: "qwen", file: "/Users/r/.qwen/projects/-Users-r-work/ca6b153a-25b0-410b-b801-fcc3a9f1eeca.jsonl", date: Date(), head: Data(row.utf8)))
        #expect(summary.title == "Reply with just OK")
        #expect(summary.session == "ca6b153a-25b0-410b-b801-fcc3a9f1eeca")
    }

    // MARK: Its hooks

    private func hook(_ payload: String) -> AgentHookEvent? {
        AgentIdentity(rawValue: "qwen")?.profile?.parseHook?(Data(payload.utf8))
    }

    @Test func itsHooksSayWhatItIsDoing() {
        let start = hook(#"{"session_id":"4e1d6f5a","transcript_path":"/Users/r/.qwen/projects/-Users-r-work/4e1d6f5a.jsonl","cwd":"/Users/r/work","hook_event_name":"SessionStart","workspace_dirs":["/Users/r/work"],"model":"qwen4-max","permission_mode":"default","source":"startup"}"#)
        #expect(start == AgentHookEvent(state: "idle", sessionID: "4e1d6f5a"))
        let prompt = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"UserPromptSubmit","workspace_dirs":["/Users/r/work"],"permission_mode":"default","prompt":"Create a file named note.txt","request_set_id":"1928cbf6"}"#)
        #expect(prompt == AgentHookEvent(state: "working", sessionID: "4e1d6f5a", turn: .start, prompt: "Create a file named note.txt"))
        let wrote = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"PostToolUse","model":"qwen4-max","permission_mode":"default","tool_use_id":"call_998668fe","tool_name":"Write","tool_input":{"file_path":"/Users/r/work/note.txt","content":"hi"},"tool_response":{"type":"create","filePath":"/Users/r/work/note.txt","content":"hi","structuredPatch":[],"originalFile":null}}"#)
        #expect(wrote == AgentHookEvent(state: "working", sessionID: "4e1d6f5a", activity: "Wrote note.txt", files: ["/Users/r/work/note.txt"]))
        let ran = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"PostToolUse","tool_name":"Bash","tool_input":{"command":"echo tiri-test","description":"Echo test string"},"tool_response":{"kind":"completed","stdout":"tiri-test","stderr":"","exitCode":0}}"#)
        #expect(ran?.activity == "Ran echo tiri-test")
        let asks = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"Notification","permission_mode":"default","notification_type":"permission_prompt","message":"Tool Write requires confirmation","details":{"toolName":"Write","toolUseId":"call_2ce0d419"}}"#)
        #expect(asks == AgentHookEvent(state: "needs-input", message: "Tool Write requires confirmation", sessionID: "4e1d6f5a"))
        let wants = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"PermissionRequest","permission_mode":"default","tool_name":"Write","tool_input":{"file_path":"/Users/r/work/note.txt","content":"hi"}}"#)
        #expect(wants == AgentHookEvent(state: "needs-input", message: "Wants to use Write", sessionID: "4e1d6f5a"))
        let done = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"Stop","model":"qwen4-max","permission_mode":"default","stop_hook_active":false,"last_assistant_message":"OK","parent_request_set_id":"1928cbf6"}"#)
        #expect(done == AgentHookEvent(state: "done", message: "OK", sessionID: "4e1d6f5a", turn: .end))
        // Waiting for the next prompt isn't news after that, and neither is closing.
        let idle = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"Notification","permission_mode":"default","notification_type":"idle_prompt","message":"Qwen Code finished responding and is awaiting input.","details":{"streamingState":"idle"}}"#)
        #expect(idle == AgentHookEvent(sessionID: "4e1d6f5a"))
        let closed = hook(#"{"session_id":"4e1d6f5a","cwd":"/Users/r/work","hook_event_name":"SessionEnd","permission_mode":"default","reason":"other"}"#)
        #expect(closed == AgentHookEvent(sessionID: "4e1d6f5a"))
    }

    @Test func aPrintRunDoesNotSpeakForTheTerminal() {
        #expect(AgentCatalog.isOneShotRun(ancestors: [["/bin/sh", "-c", "tiri hook qwen"], ["qwen", "-p", "Reply with just OK"]]))
        #expect(!AgentCatalog.isOneShotRun(ancestors: [["/bin/sh", "-c", "tiri hook qwen"], ["qwen", "--model", "token-plan/qwen4-max"]]))
    }

    /// Its settings as they really are: a provider with a key in it, and nothing of Tiri's.
    static let settings = """
    {
      "providers": {
        "token-plan": {
          "protocol": "openai",
          "baseUrl": "https://example.com/compatible-mode/v1",
          "apiKey": "sk-not-a-real-key",
          "models": [{ "model": "qwen4-max", "contextWindow": 128000, "capabilities": {} }]
        }
      },
      "model": { "name": "token-plan/qwen4-max" },
      "permissions": { "trustDirectories": ["/Users/r/work"] }
    }

    """

    @Test func itsHooksGoIntoItsSettingsAndComeOutAgain() throws {
        let qwen = try #require(AgentIdentity(rawValue: "qwen"))
        #expect(AgentIdentity.allCases.contains(qwen))
        #expect(AgentHooks.configURL(for: qwen, environment: [:], home: URL(fileURLWithPath: "/Users/r")).path == "/Users/r/.qwen/settings.json")
        #expect(AgentHooks.configURL(for: qwen, environment: ["QWEN_CONFIG_DIR": "/tmp/q"], home: URL(fileURLWithPath: "/Users/r")).path == "/tmp/q/settings.json")
        #expect(!AgentHooks.isInstalled(qwen, in: Self.settings))

        let installed = try AgentHooks.installing(qwen, in: Self.settings)
        #expect(AgentHooks.isInstalled(qwen, in: installed))
        // Everything that was there is still there, as it was written.
        for line in Self.settings.split(separator: "\n").dropFirst().dropLast() where !line.hasSuffix("}") {
            #expect(installed.contains(line), "\(line)")
        }
        let root = try #require(JSONSerialization.jsonObject(with: Data(installed.utf8)) as? [String: Any])
        #expect(((root["providers"] as? [String: Any])?["token-plan"] as? [String: Any])?["apiKey"] as? String == "sk-not-a-real-key")
        let hooks = try #require(root["hooks"] as? [String: [[String: Any]]])
        #expect(Set(hooks.keys) == ["SessionStart", "UserPromptSubmit", "PermissionRequest", "PostToolUse", "Notification", "Stop", "StopFailure"])
        for (_, entries) in hooks {
            let commands = entries.flatMap { ($0["hooks"] as? [[String: Any]]) ?? [] }.compactMap { $0["command"] as? String }
            #expect(commands == ["tiri hook qwen 2>/dev/null || true"])
        }
        // Once is enough, and Claude Code's own hooks are nothing to do with it.
        #expect(try AgentHooks.installing(qwen, in: installed) == installed)
        #expect(!AgentHooks.isInstalled(.claude, in: installed))
        #expect(!installed.contains("tiri hook claude"))
        #expect(try AgentHooks.removing(qwen, from: installed) == Self.settings)
        #expect(AgentHooks.summary(of: qwen).contains("tiri hook qwen 2>/dev/null || true"))
    }

    @Test func someoneElsesHooksInItsSettingsStay() throws {
        let qwen = try #require(AgentIdentity(rawValue: "qwen"))
        let theirs = """
        {
          "hooks": {
            "Stop": [{ "hooks": [{ "type": "command", "command": "say done" }] }],
            "PreToolUse": [{ "matcher": "Bash", "hooks": [{ "type": "command", "command": "tiri hook claude 2>/dev/null || true" }] }]
          }
        }

        """
        let installed = try AgentHooks.installing(qwen, in: theirs)
        #expect(installed.contains(#"{ "type": "command", "command": "say done" }"#))
        #expect(try AgentHooks.removing(qwen, from: installed) == theirs)
    }

    @Test func claudeCodesHooksAreStillClaudeCodes() throws {
        let installed = try AgentHooks.installing(.claude, in: "")
        #expect(installed.contains(AgentHooks.claudeCommand))
        #expect(!installed.contains("tiri hook qwen"))
        #expect(AgentIdentity(rawValue: "qwen")?.profile?.hookExample?.contains("\"command\": \"tiri hook qwen\"") == true)
    }
}
