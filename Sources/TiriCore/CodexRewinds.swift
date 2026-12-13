import Foundation

/// A Codex conversation that was rewound is kept in more than one file. Rewinding leaves the file as it
/// was and starts another, `rollout-<when>-<thread>_<segment>.jsonl`, whose first line says how much of
/// what came before still stands: `history_base`, with the thread and the number of the first line that
/// was dropped. Every line carries its number, `ordinal`, counted across all the files. The newest file
/// is what the conversation is now, and it only reads whole with the kept lines of the earlier ones.
public enum CodexRewinds {
    public struct Base: Equatable, Sendable {
        public var thread: String
        /// Lines numbered below this are kept.
        public var ordinal: Int
        /// Where that is in the file just before, when it's known.
        public var byteOffset: Int?
    }

    /// What a file carries on from, from its first line. Nil for one that starts a conversation.
    public static func base(of data: Data) -> Base? {
        let first = data[data.startIndex..<(data.firstIndex(of: 10) ?? data.endIndex)]
        guard first.range(of: Data("\"history_base\"".utf8)) != nil,
              let object = (try? JSONSerialization.jsonObject(with: first)) as? [String: Any],
              object["type"] as? String == "session_meta",
              let base = (object["payload"] as? [String: Any])?["history_base"] as? [String: Any],
              let thread = base["thread_id"] as? String, let ordinal = base["end_ordinal_exclusive"] as? Int else { return nil }
        return Base(thread: thread, ordinal: ordinal, byteOffset: base["end_byte_offset"] as? Int)
    }

    /// The start of an earlier file, up to the first line numbered `ordinal` or more. Without parsing the
    /// lines: they run to megabytes, and the number is near the start of each.
    static func kept(of earlier: Data, below ordinal: Int, byteOffset: Int? = nil) -> Data {
        var numbered = false
        var cut = earlier.count
        earlier.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
            guard let base = buffer.bindMemory(to: UInt8.self).baseAddress else { return }
            var start = 0
            while start < buffer.count {
                let found = memchr(base + start, 10, buffer.count - start)
                let end = found.map { UnsafePointer<UInt8>($0.assumingMemoryBound(to: UInt8.self)) - base } ?? buffer.count
                if let number = lineOrdinal(base + start, length: end - start) {
                    numbered = true
                    if number >= ordinal {
                        cut = start
                        break
                    }
                }
                start = end + 1
            }
        }
        // Lines without numbers can only be cut where the newer file says.
        if !numbered, let byteOffset { cut = min(max(byteOffset, 0), earlier.count) }
        return earlier.prefix(cut)
    }

    private static let ordinalKey = Array("\"ordinal\":".utf8)

    private static func lineOrdinal(_ line: UnsafePointer<UInt8>, length: Int) -> Int? {
        let head = UnsafeRawBufferPointer(start: line, count: min(length, 240))
        guard let key = head.firstRange(of: ordinalKey) else { return nil }
        var index = key.upperBound
        while index < head.count, head[index] == 0x20 { index += 1 }
        var number = 0
        var digits = 0
        while index < head.count, digits < 15, head[index] >= 0x30, head[index] <= 0x39 {
            number = number * 10 + Int(head[index] - 0x30)
            digits += 1
            index += 1
        }
        return digits > 0 ? number : nil
    }

    /// Putting one back together a file at a time, the newest first, so that the files can be read
    /// wherever they are: on this Mac, or on a server.
    public struct Walk: Sendable {
        /// What's still missing: the lines of this thread numbered below this, in the newest file older than `file`.
        public private(set) var wanted: Base?
        public private(set) var file: String
        private var parts: [Data]

        public init(latest: Data, file: String) {
            parts = [latest]
            self.file = file
            wanted = CodexRewinds.base(of: latest)
        }

        public mutating func add(_ earlier: Data, file: String) {
            guard let wanted else { return }
            parts.insert(CodexRewinds.kept(of: earlier, below: wanted.ordinal, byteOffset: wanted.byteOffset), at: 0)
            self.file = file
            // An earlier file can carry on from one before it too, and what it kept is cut where this one
            // was, if that comes sooner. Never without end, whatever the files say.
            self.wanted = parts.count > 64 ? nil : CodexRewinds.base(of: earlier).map { before in
                Base(thread: before.thread, ordinal: min(before.ordinal, wanted.ordinal), byteOffset: before.ordinal <= wanted.ordinal ? before.byteOffset : nil)
            }
        }

        public var whole: Data {
            guard parts.count > 1 else { return parts[0] }
            var whole = Data()
            for part in parts where !part.isEmpty {
                whole.append(part)
                if part.last != 10 { whole.append(10) }
            }
            return whole
        }
    }

    /// Lists every file of a thread, whichever day's folder it's in. The same on a Mac and on a server.
    static func listScript(thread: String, beside file: String) -> String? {
        // It goes into a shell pattern, and a thread's name is only ever these.
        guard !thread.isEmpty, thread.allSatisfy({ $0.isHexDigit || $0 == "-" }) else { return nil }
        var root = file
        for _ in 0..<4 { root = (root as NSString).deletingLastPathComponent }
        return "ls -- \(ShellQuote.quote(root))/*/*/*/rollout-*-\(thread)*.jsonl 2>/dev/null\nexit 0\n"
    }

    /// The newest of these made before `file`: the one it carried on from. A name begins with when it was made.
    static func newest(of files: [String], before file: String) -> String? {
        let name = { (path: String) in (path as NSString).lastPathComponent }
        return files.filter { $0 != file && name($0) < name(file) }.max { name($0) < name($1) }
    }

    private static func files(thread: String, beside file: String) -> [String] {
        guard !thread.isEmpty else { return [] }
        var folders = [file]
        for _ in 0..<4 { folders = folders.map { ($0 as NSString).deletingLastPathComponent } }
        for _ in 0..<3 {
            folders = folders.flatMap { folder in
                ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { !$0.hasPrefix(".") }.map { folder + "/" + $0 }
            }
        }
        return folders.flatMap { folder in
            ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [])
                .filter { $0.hasPrefix("rollout-") && $0.hasSuffix(".jsonl") && $0.contains("-" + thread) }.map { folder + "/" + $0 }
        }
    }

    /// The whole of a conversation on this Mac, given its newest file. Unchanged if it was never rewound.
    public static func whole(_ data: Data, file: String) -> Data {
        var walk = Walk(latest: data, file: file)
        while let wanted = walk.wanted {
            guard let earlier = newest(of: files(thread: wanted.thread, beside: walk.file), before: walk.file),
                  let part = try? Data(contentsOf: URL(fileURLWithPath: earlier), options: .mappedIfSafe) else { break }
            walk.add(part, file: earlier)
        }
        return walk.whole
    }

    /// The same where the files have to be asked for: `run` runs a script where they are.
    public static func whole(_ data: Data, file: String, run: @Sendable (String) async -> Data?) async -> Data {
        var walk = Walk(latest: data, file: file)
        while let wanted = walk.wanted {
            guard let script = listScript(thread: wanted.thread, beside: walk.file), let listed = await run(script),
                  let earlier = newest(of: String(decoding: listed, as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init), before: walk.file),
                  let part = await run("cat -- \(ShellQuote.quote(earlier))") else { break }
            walk.add(part, file: earlier)
        }
        return walk.whole
    }

    /// What `Conversations.summary` notes as it reads the start of a file, for `latest(of:)` to go on.
    struct Marks {
        var keepsBelow: Int?
        var titleLine: Int?
        private var titled = false

        mutating func note(_ object: [String: Any], titled isTitled: Bool) {
            if object["type"] as? String == "session_meta" {
                keepsBelow = keepsBelow ?? ((object["payload"] as? [String: Any])?["history_base"] as? [String: Any])?["end_ordinal_exclusive"] as? Int
            } else if isTitled, !titled {
                titled = true
                titleLine = object["ordinal"] as? Int
            }
        }

        func marking(_ summary: ConversationSummary) -> ConversationSummary {
            var summary = summary
            summary.keepsBelow = keepsBelow
            summary.titleLine = titleLine
            return summary
        }
    }

    /// One conversation from the files it's in: the newest is where it is now, and it's about the first
    /// thing asked that's still part of it, which is mostly in the oldest.
    static func latest(of versions: [ConversationSummary]) -> ConversationSummary {
        let name = { (summary: ConversationSummary) in (summary.file as NSString).lastPathComponent }
        let ordered = versions.sorted { name($0) < name($1) }
        guard var latest = ordered.last else { return versions[0] }
        latest.date = versions.map(\.date).max() ?? latest.date
        var limit = Int.max
        for version in ordered.reversed() {
            // One read before lines were counted is taken to be kept.
            if version.titleLine.map({ $0 < limit }) ?? (limit > 0) { latest.title = version.title }
            if let keeps = version.keepsBelow { limit = min(limit, keeps) }
        }
        return latest
    }
}

extension Conversations {
    /// Each file of a rewound Codex conversation is listed, since each is read when it changes.
    static func listingKey(_ summary: ConversationSummary) -> String {
        isCodex(summary) ? summary.id + "\n" + summary.file : summary.id
    }

    private static func isCodex(_ summary: ConversationSummary) -> Bool {
        AgentCatalog.profile(id: summary.agent)?.conversationFormat == .codex
    }

    /// One row for a conversation that's in more than one file, where the first of its files was.
    public static func latestVersions(_ summaries: [ConversationSummary]) -> [ConversationSummary] {
        var versions: [String: [ConversationSummary]] = [:]
        for summary in summaries where isCodex(summary) { versions[summary.id + "\n" + (summary.destination ?? ""), default: []].append(summary) }
        guard versions.values.contains(where: { $0.count > 1 }) else { return summaries }
        var seen = Set<String>()
        return summaries.compactMap { summary in
            guard isCodex(summary), let all = versions[summary.id + "\n" + (summary.destination ?? "")], all.count > 1 else { return summary }
            return seen.insert(summary.id + "\n" + (summary.destination ?? "")).inserted ? CodexRewinds.latest(of: all) : nil
        }
    }

    /// The file as it is, joined to what came before it if it carries on a rewound conversation on this Mac.
    public static func whole(_ data: Data, of conversation: ConversationSummary) -> Data {
        guard conversation.destination == nil, isCodex(conversation) else { return data }
        return CodexRewinds.whole(data, file: conversation.file)
    }

    /// The same for one on a server, where `run` runs a script.
    public static func whole(_ data: Data, of conversation: ConversationSummary, run: @Sendable (String) async -> Data?) async -> Data {
        guard isCodex(conversation) else { return data }
        return await CodexRewinds.whole(data, file: conversation.file, run: run)
    }
}
