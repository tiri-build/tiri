import Foundation
import Testing
@testable import TiriCore

/// Shaped like the files Codex writes when a conversation is rewound: field for field, from a real one.
@Suite struct CodexRewindTests {
    private let thread = "01a26f92-a72c-7f51-8c5a-397d477893fe"

    private func line(_ ordinal: Int, _ type: String, _ payload: [String: Any]) -> String {
        // The number comes before the payload, as Codex writes it.
        let body = String(decoding: try! JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]), as: UTF8.self)
        return "{\"timestamp\":\"2026-12-13T13:24:12.628Z\",\"ordinal\":\(ordinal),\"type\":\"\(type)\",\"payload\":\(body)}"
    }

    private func meta(_ ordinal: Int, base: Int? = nil, baseThread: String? = nil) -> String {
        var payload: [String: Any] = ["id": thread, "session_id": thread, "cwd": "/work", "source": "vscode", "history_mode": "paginated"]
        if let base { payload["history_base"] = ["thread_id": baseThread ?? thread, "end_ordinal_exclusive": base, "end_byte_offset": 1] }
        return line(ordinal, "session_meta", payload)
    }

    private func you(_ ordinal: Int, _ text: String) -> String {
        line(ordinal, "response_item", ["type": "message", "role": "user", "content": [["type": "input_text", "text": text]]])
    }

    private func agent(_ ordinal: Int, _ text: String) -> String {
        line(ordinal, "response_item", ["type": "message", "role": "assistant", "content": [["type": "output_text", "text": text]]])
    }

    private func file(_ lines: [String]) -> Data { Data((lines.joined(separator: "\n") + "\n").utf8) }

    /// What was said first, what was said next and then taken back, and what was said instead.
    private var first: Data {
        file([meta(0), you(1, "Is Value worth redesigning?"), agent(2, "Worth studying."), line(3, "event_msg", ["type": "task_complete"]),
              you(4, "The old second question"), agent(5, "The old second answer")])
    }

    private var second: Data {
        file([meta(4, base: 4), you(5, "The new second question"), agent(6, "The new second answer"), you(7, "Thanks"), agent(8, "Any time.")])
    }

    private func sessions(_ files: [(day: String, name: String, data: Data)]) throws -> String {
        let root = NSTemporaryDirectory() + "tiri-rewinds-" + UUID().uuidString + "/.codex/sessions"
        for file in files {
            try FileManager.default.createDirectory(atPath: root + "/" + file.day, withIntermediateDirectories: true)
            try file.data.write(to: URL(fileURLWithPath: root + "/" + file.day + "/" + file.name))
        }
        return root
    }

    private func summary(_ path: String, _ data: Data, seconds: Double = 0) throws -> ConversationSummary {
        try #require(Conversations.summary(agent: "codex", file: path, date: Date(timeIntervalSince1970: seconds), head: data))
    }

    @Test func aRewoundConversationReadsAsItIsNow() throws {
        let root = try sessions([("2026/12/13", "rollout-2026-12-13T21-23-31-\(thread).jsonl", first),
                                 ("2026/12/13", "rollout-2026-12-13T21-41-17-\(thread)_01a26fa2-e968-7b21-b2f4-71af901ccba2.jsonl", second)])
        defer { try? FileManager.default.removeItem(atPath: ((root as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent) }
        let path = root + "/2026/12/13/rollout-2026-12-13T21-41-17-\(thread)_01a26fa2-e968-7b21-b2f4-71af901ccba2.jsonl"
        let latest = try summary(path, second)
        #expect(latest.keepsBelow == 4)
        #expect(latest.titleLine == 5)
        let text = Conversations.markdown(Conversations.whole(second, of: latest), summary: latest)
        let said = ["Is Value worth redesigning?", "Worth studying.", "The new second question", "The new second answer", "Thanks", "Any time."]
        var from = text.startIndex
        for words in said {
            let found = try #require(text.range(of: words, range: from..<text.endIndex), "\(words) is missing or out of order")
            from = found.upperBound
        }
        #expect(!text.contains("The old second"))
        // One that was never rewound is left exactly as it is.
        let old = try summary(root + "/2026/12/13/rollout-2026-12-13T21-23-31-\(thread).jsonl", first)
        #expect(old.keepsBelow == nil)
        #expect(old.titleLine == 1)
        #expect(Conversations.whole(first, of: old) == first)
    }

    @Test func rewoundMoreThanOnceAndOnAnotherDay() throws {
        // Rewound again from within the second file, and then to before anything the second one added.
        let third = file([meta(7, base: 7), you(8, "A third try"), agent(9, "Third answer")])
        let fourth = file([meta(4, base: 4), you(5, "Starting the second question over"), agent(6, "Fourth answer")])
        let names = ["rollout-2026-12-13T21-23-31-\(thread).jsonl", "rollout-2026-12-13T21-41-17-\(thread)_aaaa.jsonl",
                     "rollout-2026-12-14T09-00-00-\(thread)_bbbb.jsonl", "rollout-2026-12-15T09-00-00-\(thread)_cccc.jsonl"]
        let root = try sessions([("2026/12/13", names[0], first), ("2026/12/13", names[1], second), ("2026/12/14", names[2], third), ("2026/12/15", names[3], fourth),
                                 // Someone else's, which mustn't be taken for this one's.
                                 ("2026/12/14", "rollout-2026-12-14T08-00-00-ffffffff-0000-0000-0000-000000000000.jsonl", file([meta(0), you(1, "Another conversation")]))])
        defer { try? FileManager.default.removeItem(atPath: ((root as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent) }
        let whole = { (data: Data, day: String, name: String) in String(decoding: CodexRewinds.whole(data, file: root + "/" + day + "/" + name), as: UTF8.self) }
        let afterThree = whole(third, "2026/12/14", names[2])
        for words in ["Is Value worth redesigning?", "The new second question", "The new second answer", "A third try"] { #expect(afterThree.contains(words)) }
        for words in ["The old second", "Thanks", "Any time.", "Another conversation"] { #expect(!afterThree.contains(words)) }
        let afterFour = whole(fourth, "2026/12/15", names[3])
        for words in ["Is Value worth redesigning?", "Worth studying.", "Starting the second question over"] { #expect(afterFour.contains(words)) }
        for words in ["The old second", "The new second", "Thanks", "A third try", "Another conversation"] { #expect(!afterFour.contains(words)) }
        // Whole lines, in order, each once.
        let numbers = afterFour.split(separator: "\n").map { ((try? JSONSerialization.jsonObject(with: Data($0.utf8))) as? [String: Any])?["ordinal"] as? Int }
        #expect(numbers == [0, 1, 2, 3, 4, 5, 6])
    }

    @Test func theSameThroughAShellAsOnAServer() async throws {
        let names = ["rollout-2026-12-12T21-23-31-\(thread).jsonl", "rollout-2026-12-13T21-41-17-\(thread)_aaaa.jsonl"]
        let root = try sessions([("2026/12/12", names[0], first), ("2026/12/13", names[1], second)])
        defer { try? FileManager.default.removeItem(atPath: ((root as NSString).deletingLastPathComponent as NSString).deletingLastPathComponent) }
        let path = root + "/2026/12/13/" + names[1]
        var remote = try summary(path, second)
        remote.destination = "server"
        // Nothing of a server's is looked for on this Mac.
        #expect(Conversations.whole(second, of: remote) == second)
        let joined = await Conversations.whole(second, of: remote) { script in
            let process = Process()
            let pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", script]
            process.standardOutput = pipe
            guard (try? process.run()) != nil else { return nil }
            let output = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return output
        }
        #expect(joined == CodexRewinds.whole(second, file: path))
        #expect(String(decoding: joined, as: UTF8.self).contains("Is Value worth redesigning?"))
        // A thread's name goes into a pattern, so nothing else may.
        #expect(CodexRewinds.listScript(thread: "x; rm -rf /", beside: path) == nil)
    }

    @Test func itIsOneRowAboutWhatItBeganWith() throws {
        let old = try summary("/h/.codex/sessions/2026/12/13/rollout-2026-12-13T21-23-31-\(thread).jsonl", first, seconds: 100)
        let new = try summary("/h/.codex/sessions/2026/12/13/rollout-2026-12-13T21-41-17-\(thread)_aaaa.jsonl", second, seconds: 200)
        let other = try summary("/h/.codex/sessions/2026/12/13/rollout-2026-12-13T08-00-00-ffff.jsonl",
                                file([line(0, "session_meta", ["id": "ffff", "cwd": "/work", "source": "cli"]), you(1, "Another conversation")]), seconds: 150)
        let rows = Conversations.latestVersions([new, other, old])
        #expect(rows.map(\.session) == [thread, "ffff"])
        #expect(rows[0].file == new.file)
        #expect(rows[0].date == new.date)
        #expect(rows[0].title == "Is Value worth redesigning?")
        #expect(rows[0].resumeCommand == "codex resume \(thread)")
        #expect(Conversations.latestVersions([other, old]) == [other, old])
        // Read before lines were counted, as a list kept from an earlier version has them.
        var oldPlain = old, newPlain = new
        (oldPlain.keepsBelow, oldPlain.titleLine, newPlain.keepsBelow, newPlain.titleLine) = (nil, nil, nil, nil)
        let plain = Conversations.latestVersions([oldPlain, newPlain])
        #expect(plain.map(\.file) == [new.file])
        #expect(plain[0].title == "Is Value worth redesigning?")
        // Rewound to before the first thing asked: what was asked instead is what it's about now.
        let again = file([meta(1, base: 1), you(2, "A different first question"), agent(3, "A different answer")])
        let restarted = try summary("/h/.codex/sessions/2026/12/14/rollout-2026-12-14T09-00-00-\(thread)_bbbb.jsonl", again, seconds: 300)
        let afterRestart = Conversations.latestVersions([old, new, restarted])
        #expect(afterRestart.map(\.file) == [restarted.file])
        #expect(afterRestart[0].title == "A different first question")
    }

    @Test func bothFilesAreListedAndOthersStillOnce() throws {
        var listing = Data()
        let claude = Data(#"{"type":"user","message":{"role":"user","content":"Fix the login"},"cwd":"/work","sessionId":"abc"}"#.utf8)
        for (agent, path, seconds, body) in [("codex", "/h/rollout-2026-12-13T21-41-17-\(thread)_aaaa.jsonl", "300", second),
                                             ("codex", "/h/rollout-2026-12-13T21-23-31-\(thread).jsonl", "200", first),
                                             ("claude", "/h/abc.jsonl", "100", claude), ("claude", "/h/agent-abc.jsonl", "90", claude)] {
            listing.append(0x1E)
            listing.append(Data("\(agent)\t\(seconds)\t\(path)\n".utf8))
            listing.append(body)
            listing.append(10)
        }
        let found = Conversations.parseListing(listing)
        #expect(found.map(\.file) == ["/h/rollout-2026-12-13T21-41-17-\(thread)_aaaa.jsonl", "/h/rollout-2026-12-13T21-23-31-\(thread).jsonl", "/h/abc.jsonl"])
        #expect(Conversations.latestVersions(found).map(\.id) == ["codex:" + thread, "claude:abc"])
    }

    @Test func aListKeptFromBeforeStillReads() throws {
        // Saved without the new fields, and with them: either way round.
        let before = #"{"agent":"codex","session":"s","file":"/h/r.jsonl","title":"T","cwd":"/w","date":818861885}"#
        let read = try JSONDecoder().decode(ConversationSummary.self, from: Data(before.utf8))
        #expect(read.keepsBelow == nil && read.titleLine == nil && read.title == "T")
        var marked = read
        marked.keepsBelow = 54
        marked.titleLine = 59
        #expect(try JSONDecoder().decode(ConversationSummary.self, from: JSONEncoder().encode(marked)) == marked)
    }
}
