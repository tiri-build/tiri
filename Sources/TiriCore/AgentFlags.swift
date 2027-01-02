import Foundation

/// The options an agent was started with, for starting it the same way when it comes back. What picks or
/// makes a conversation is left out, since the one being resumed takes its place, and so is anything that
/// could be a prompt: `claude "delete old migrations"` must not run that again on every relaunch.
public enum AgentFlags {
    /// One word of a command line: how it was written, and what the agent gets.
    struct Word: Equatable {
        var raw: String
        var value: String
        var isOption: Bool { value.count > 1 && value.hasPrefix("-") }
        init(raw: String, value: String) {
            self.raw = raw
            self.value = value
        }
        init(_ value: String) { self.init(raw: ShellQuote.quote(value), value: value) }
    }

    /// What's known about an agent's options. One that's in none of these is kept only when it stands alone: what
    /// follows it, or its `=`, could be a prompt.
    private struct Known {
        /// Alone, so a word after one is a prompt.
        var switches: Set<String> = []
        /// With one value, whatever is in it.
        var valued: Set<String> = []
        /// With every word up to the next option.
        var lists: Set<String> = []
        /// About which conversation it is or where it starts, which is settled already. With a value or without.
        var starting: Set<String> = []
    }

    private static let known: [String: Known] = [
        "claude": Known(
            switches: ["--dangerously-skip-permissions", "--allow-dangerously-skip-permissions", "--verbose", "--ide", "--chrome", "--no-chrome",
                       "--strict-mcp-config", "--disable-slash-commands", "--safe-mode", "--bare", "--brief", "--ax-screen-reader", "--restricted",
                       // These can take a word, and a prompt after one looks just like it.
                       "--debug", "-d", "--remote-control", "--prompt-suggestions"],
            valued: ["--model", "--permission-mode", "--effort", "--agent", "--agents", "--settings", "--setting-sources", "--fallback-model",
                     "--append-system-prompt", "--system-prompt", "--append-system-prompt-file", "--system-prompt-file", "--plugin-dir", "--plugin-url",
                     "--debug-file", "--autocompact", "--name", "-n", "--remote-control-session-name-prefix", "--system-prompt-snapshot"],
            lists: ["--add-dir", "--allowedTools", "--allowed-tools", "--disallowedTools", "--disallowed-tools", "--mcp-config", "--tools", "--betas"],
            starting: ["--session-id", "--fork-session", "--from-pr", "--teleport", "--worktree", "-w", "--tmux", "--bg", "--background", "--cloud",
                       "--environment", "--desktop", "--file"]),
        "codex": Known(
            switches: ["--oss", "--search", "--full-auto", "--dangerously-bypass-approvals-and-sandbox", "--yolo", "--no-alt-screen", "--strict-config",
                       "--approve-for-me", "--dangerously-bypass-hook-trust", "--no-daemon"],
            valued: ["-c", "--config", "-m", "--model", "-p", "--profile", "-s", "--sandbox", "-a", "--ask-for-approval", "-C", "--cd", "--enable",
                     "--disable", "--add-dir", "--local-provider", "--remote", "--remote-auth-token-env"],
            starting: ["--last", "--all", "-i", "--image", "--worktree"]),
        "grok": Known(
            switches: ["--always-approve", "--debug", "--disable-web-search", "--fullscreen", "--minimal", "--no-alt-screen", "--no-plan", "--no-subagents"],
            valued: ["--add-dir", "--agent", "--agents", "--allow", "--deny", "--cwd", "--debug-file", "--disallowed-tools", "--leader-socket", "-m", "--model",
                     "--max-turns", "--permission-mode", "--reasoning-effort", "--rules", "--sandbox", "--system-prompt-override", "--tools"],
            starting: ["--session-id", "-s", "--fork-session", "--restore-code", "--worktree", "-w", "--worktree-ref"]),
        "agy": Known(switches: ["--dangerously-skip-permissions"], valued: ["--model", "--add-dir"]),
        "qwen": Known(switches: QwenCode.switches, valued: QwenCode.valued, lists: QwenCode.lists, starting: QwenCode.starting),
    ]
    /// For an agent with no entry. A model is called the same everywhere.
    private static let usual = Known(valued: ["--model", "-m"])

    /// The options worth starting it with again, as they'd be typed. Empty for none.
    public static func worthKeeping(_ arguments: [String], agent: String) -> String {
        kept(arguments.map { Word($0) }, profile: AgentCatalog.profile(id: agent)).words.map(\.raw).joined(separator: " ")
    }

    static func kept(_ words: [Word], profile: AgentProfile?) -> (words: [Word], hasPrompt: Bool) {
        let known = profile.flatMap { Self.known[$0.id] } ?? usual
        let resuming = (profile?.resumingFlags ?? ["--continue", "--resume", "-c"]).subtracting(known.valued)
        var rest = words[...]
        // `codex resume <id>`: the id is dropped below, with anything else that isn't an option.
        var pickedConversation = false
        if let first = rest.first, (profile?.resumingSubcommands ?? ["resume"]).contains(first.value) {
            rest = rest.dropFirst()
            pickedConversation = true
        }
        var kept: [Word] = []
        var hasPrompt = false
        while let word = rest.popFirst() {
            // Everything after a bare `--` is a prompt.
            if word.value == "--" {
                hasPrompt = hasPrompt || !rest.isEmpty
                break
            }
            guard word.isOption else {
                if pickedConversation { pickedConversation = false } else { hasPrompt = true }
                continue
            }
            let name = String(word.value.prefix { $0 != "=" })
            let holdsValue = word.value.contains("=")
            if resuming.contains(name) || known.starting.contains(name) {
                if !holdsValue, let next = rest.first, !next.isOption {
                    rest = rest.dropFirst()
                    // Continuing takes no value, and no conversation's name has the look of a sentence.
                    if name == "-c" || name == "--continue" || next.value.contains(where: \.isWhitespace) { hasPrompt = true }
                }
            } else if known.switches.contains(name) {
                kept.append(word)
            } else if known.valued.contains(name) {
                kept.append(word)
                if !holdsValue, let value = rest.popFirst() { kept.append(value) }
            } else if known.lists.contains(name) {
                kept.append(word)
                while !holdsValue, let next = rest.first, !next.isOption { kept.append(rest.removeFirst()) }
            } else if holdsValue {
                // `--prompt=fix it`, for all that's known here.
                hasPrompt = true
            } else if let next = rest.first, !next.isOption {
                // Its value, or a prompt after a switch. `codex --new-switch /init` must not run /init again.
                rest = rest.dropFirst()
                hasPrompt = true
            } else {
                kept.append(word)
            }
        }
        // What's typed at a prompt must stay one line.
        if kept.contains(where: { $0.value.unicodeScalars.contains { $0.properties.generalCategory == .control } }) { return ([], hasPrompt) }
        return (kept, hasPrompt)
    }

    /// Whether any of these options is there, alone or as `--option=value`.
    static func has(_ options: Set<String>, in arguments: some Sequence<String>) -> Bool {
        arguments.contains { options.contains($0) || ($0.hasPrefix("--") && options.contains(String($0.prefix { $0 != "=" }))) }
    }

    /// A command as its words, each kept as it was written so that `~` and `$HOME` still mean what they did.
    /// Nil for more than one simple command.
    static func words(_ command: String) -> [Word]? {
        var words: [Word] = []
        var raw = "", value = ""
        var started = false
        var quote: Character?
        var characters = Array(command)[...]
        while let character = characters.popFirst() {
            if let open = quote {
                raw.append(character)
                if character == open { quote = nil } else if open == "\"", character == "\\", let next = characters.popFirst() {
                    raw.append(next)
                    value.append(next)
                } else if open == "\"", character == "`" || (character == "$" && characters.first == "(") {
                    return nil
                } else { value.append(character) }
                continue
            }
            switch character {
            case " ", "\t":
                if started { words.append(Word(raw: raw, value: value)) }
                (raw, value, started) = ("", "", false)
                continue
            case "'", "\"": quote = character
            case "\\":
                guard let next = characters.popFirst() else { return nil }
                raw.append(character)
                raw.append(next)
                value.append(next)
                started = true
                continue
            case ";", "|", "&", "<", ">", "(", ")", "`", "\n", "\r": return nil
            case "#" where !started: return nil
            default: value.append(character)
            }
            raw.append(character)
            started = true
        }
        guard quote == nil else { return nil }
        if started { words.append(Word(raw: raw, value: value)) }
        return words
    }

    /// `NAME=value` in front of a command, which sets it for that command alone.
    static func isAssignment(_ word: String) -> Bool { word.prefixMatch(of: /[A-Za-z_][A-Za-z0-9_]*=/) != nil }

    /// The program a command runs, past anything it sets first.
    public static func program(of command: String) -> String? {
        words(command)?.first { !isAssignment($0.raw) }?.value ?? command.split(separator: " ").first.map(String.init)
    }

    /// Setting the agent's configuration folder in front of its command. Nil when there's nothing to set.
    static func configAssignment(_ folder: String?, profile: AgentProfile?) -> String? {
        guard let folder, folder.hasPrefix("/"), let variable = profile?.configDirectoryVariable,
              !folder.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) else { return nil }
        return variable + "=" + ShellQuote.quote(folder)
    }

    /// What follows the agent in what a process was started with. An agent run by node has node first.
    public static func arguments(of commandLine: [String], agent: String) -> [String]? {
        guard let profile = AgentCatalog.profile(id: agent) else { return nil }
        for (index, token) in commandLine.prefix(3).enumerated() {
            let name = (token as NSString).lastPathComponent.lowercased()
            if profile.executableNames.contains(name) || profile.pathFragments.contains(where: token.lowercased().contains) {
                return Array(commandLine.dropFirst(index + 1))
            }
        }
        return nil
    }
}
