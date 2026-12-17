import Foundation
import Testing
@testable import TiriCore

@Suite struct FileMovingTests {
    @Test func onlyWhatWouldReallyMoveDoes() {
        let plan = FileMoving.plan(["/p/a.txt", "/p/lib/b.txt", "/p/src", "/p/src/c.txt", "/p/a.txt"], into: "/p/lib")
        #expect(plan.moves == [.init(from: "/p/a.txt", to: "/p/lib/a.txt"), .init(from: "/p/src", to: "/p/lib/src")])
        #expect(plan.problems.isEmpty)
        #expect(FileMoving.plan(["/p/src"], into: "/p/src/deep").problems == [.intoItself("src")])
        #expect(FileMoving.plan(["/p/src"], into: "/p/src").moves.isEmpty)
        #expect(FileMoving.plan(["/private/tmp/a"], into: "/private/tmp/b/").moves == [.init(from: "/private/tmp/a", to: "/private/tmp/b/a")])
        // Only the start of a name in common.
        #expect(FileMoving.plan(["/p/src"], into: "/p/src2").moves.count == 1)
    }

    @Test func nothingIsReplacedAndItCanGoBack() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent("tiri-move-\(UUID().uuidString)").path
        defer { try? manager.removeItem(atPath: root) }
        try manager.createDirectory(atPath: root + "/lib", withIntermediateDirectories: true)
        for (path, text) in [("/a", "a"), ("/b", "b"), ("/lib/b", "other")] { try text.write(toFile: root + path, atomically: true, encoding: .utf8) }
        try manager.createSymbolicLink(atPath: root + "/lib/c", withDestinationPath: "/nowhere-at-all")
        try "c".write(toFile: root + "/c", atomically: true, encoding: .utf8)
        let result = FileMoving.perform(FileMoving.plan(["/a", "/b", "/c"].map { root + $0 }, into: root + "/lib").moves)
        #expect(result.moved.map(\.to) == [root + "/lib/a"])
        #expect(result.problems == [.taken("b", folder: "lib"), .taken("c", folder: "lib")])
        #expect(try String(contentsOfFile: root + "/lib/b", encoding: .utf8) == "other")
        #expect(manager.fileExists(atPath: root + "/b"))
        #expect(FileMoving.perform(result.moved.map(\.back)).moved.count == 1)
        #expect(manager.fileExists(atPath: root + "/a"))
    }

    @Test func theServersScriptRefusesATakenName() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent("tiri move \(UUID().uuidString)").path
        defer { try? manager.removeItem(atPath: root) }
        try manager.createDirectory(atPath: root, withIntermediateDirectories: true)
        for name in ["it's a", "taken"] { try name.write(toFile: root + "/" + name, atomically: true, encoding: .utf8) }
        func run(_ to: String) throws -> Int32 {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", FileMoving.script(from: root + "/it's a", to: root + "/" + to)]
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        }
        #expect(try run("taken") == FileMoving.takenStatus)
        #expect(try run("free") == 0)
        #expect(try String(contentsOfFile: root + "/taken", encoding: .utf8) == "taken")
        #expect(try String(contentsOfFile: root + "/free", encoding: .utf8) == "it's a")
    }

    @Test func notesGoWithTheirFile() {
        var workspace = Workspace(name: "w", folders: ["/p"])
        workspace.review = [ReviewComment(path: "/p/a.swift", firstLine: 2, text: "x"), ReviewComment(path: "/p/a.swift", commit: "abc", text: "y"),
                            ReviewComment(path: "/p/ab.swift", text: "z")]
        _ = workspace.retargetFiles(from: "/p/a.swift", to: "/p/lib/a.swift")
        #expect(workspace.review.map(\.path) == ["/p/lib/a.swift", "/p/a.swift", "/p/ab.swift"])
    }

    @Test func aServersCopyMovesWithItsContents() throws {
        let connection = RemoteConnection(destination: "move-\(UUID().uuidString.prefix(8))", controlPath: "/tmp/none", helperDirectory: "/tmp/none")
        let manager = FileManager.default
        let old = connection.map.local("/srv/app/src"), new = connection.map.local("/srv/app/lib/src")
        defer { try? manager.removeItem(atPath: RemoteMirror.localRoot(of: connection.destination)) }
        try manager.createDirectory(atPath: old, withIntermediateDirectories: true)
        try "hello".write(toFile: old + "/a.txt", atomically: true, encoding: .utf8)
        connection.follow(from: "/srv/app/src", to: "/srv/app/lib/src")
        #expect(try String(contentsOfFile: new + "/a.txt", encoding: .utf8) == "hello")
        #expect(!manager.fileExists(atPath: old))
        // Never over something that's there.
        try manager.createDirectory(atPath: old, withIntermediateDirectories: true)
        connection.follow(from: "/srv/app/src", to: "/srv/app/lib/src")
        #expect(manager.fileExists(atPath: old))
        #expect(manager.fileExists(atPath: new + "/a.txt"))
    }
}
