import Foundation

/// Qwen Code, as of 1.0. It keeps Claude Code's shapes under names of its own: a conversation is
/// `~/.qwen/projects/<folder>/<session>.jsonl` with one event per line, hooks go in `settings.json` and get
/// the same payload on stdin, and QWEN_CONFIG_DIR moves the lot. All of it was read from 1.0.0-preview.2's
/// own files and a real run, not from its documents.
enum QwenCode {
    static let profile = AgentProfile(
        id: "qwen", title: "Qwen Code", command: "qwen", website: "https://qwenlm.github.io/qwen-code-docs/", symbol: "q.circle",
        // It installs as ~/.qwen/bin/qwen/qwen-<version>, with `qwen` linked to it.
        executableNames: ["qwen"], pathFragments: ["/.qwen/bin/qwen/"],
        // `@a.ts#L12-20`, as Claude Code writes it.
        mentionPrefix: "@", lineStyle: .hash, speaksEditorProtocol: false,
        continueCommand: "qwen --continue", resumeCommand: "qwen --resume {id}",
        resumingFlags: ["--continue", "--resume", "-c", "-r"], resumingSubcommands: [],
        oneShotFlags: ["-p", "--print", "--list-sessions", "--list-models", "--delete-session"],
        oneShotSubcommands: ["mcp", "plugin", "plugins", "skill", "skills"],
        configDirectory: ".qwen", configDirectoryVariable: "QWEN_CONFIG_DIR",
        hookInstall: .jsonSettings(file: "settings.json"),
        hookEvents: ["SessionStart", "UserPromptSubmit", "PermissionRequest", "PostToolUse", "Notification", "Stop", "StopFailure"],
        // The fields Tiri reads are Claude Code's, name for name: session_id, hook_event_name, prompt, tool_name,
        // tool_input, notification_type, message, last_assistant_message.
        parseHook: { AgentHookEvent.parseClaude($0) }, claimsHookPayload: nil, alsoRunsHooksOf: nil,
        hookExample: hooks,
        // The first for `--continue`, the second for `--resume` with a session it doesn't have in that folder.
        nothingToResume: ["No conversation found to continue", "Invalid session identifier"],
        conversationFiles: "projects/*/*.jsonl", conversationFormat: .claude,
        conversationStart: "\"type\": ?\"user\"")

    /// For `tiri hooks qwen`.
    static let hooks = #"""
    # ~/.qwen/settings.json
    {
      "hooks": {
        "SessionStart": [{ "hooks": [{ "type": "command", "async": true, "command": "tiri hook qwen" }] }],
        "UserPromptSubmit": [{ "hooks": [{ "type": "command", "async": true, "command": "tiri hook qwen" }] }],
        "PermissionRequest": [{ "hooks": [{ "type": "command", "async": true, "command": "tiri hook qwen" }] }],
        "PostToolUse": [{ "hooks": [{ "type": "command", "async": true, "command": "tiri hook qwen" }] }],
        "Notification": [{ "hooks": [{ "type": "command", "async": true, "command": "tiri hook qwen" }] }],
        "Stop": [{ "hooks": [{ "type": "command", "async": true, "command": "tiri hook qwen" }] }],
        "StopFailure": [{ "hooks": [{ "type": "command", "async": true, "command": "tiri hook qwen" }] }]
      }
    }
    """#

    /// What's known of its options, for starting it the same way when it comes back. From `qwen --help`.
    static let switches: Set<String> = ["--dangerously-skip-permissions", "--strict-mcp-config", "--debug", "-d"]
    // Its `-w` is the folder to work in, and a conversation is only found again from that folder.
    static let valued: Set<String> = ["--model", "-m", "--reasoning-effort", "--thinking", "--thinking-budget", "--context-window", "--config-dir",
                                      "--cwd", "-w", "--permission-mode", "--allowed-mcp-server-names", "--allowed-tools", "--disallowed-tools",
                                      "--plugin-dir", "--name", "-n", "--add-dir", "--max-output-tokens", "--agent", "--agents",
                                      "--append-system-prompt", "--system-prompt", "--output-style", "--max-model-request-retries", "--mcp-config",
                                      "--setting-sources", "--settings"]
    static let lists: Set<String> = ["--tools"]
    static let starting: Set<String> = ["--session-id", "--fork-session", "--worktree", "--attachment", "--prompt-interactive", "-i"]
}
