import Foundation
import Testing
@testable import TiriCore

@Suite struct SavedScreensTests {
    private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tiri-screens-\(UUID().uuidString)")

    @Test func aScreenIsKeptForItsOwnerOnly() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        SavedScreens.write("one\r\n\u{1B}[0;1mtwo", for: "i-1", in: folder)
        SavedScreens.write("three", for: "i-1", in: folder)
        #expect(SavedScreens.read("i-1", in: folder)?.screen == "three")
        let file = try FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent("i-1.screen").path)
        #expect((file[.posixPermissions] as? Int) == 0o600)
        #expect((try FileManager.default.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int) == 0o700)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["i-1.screen"])
    }

    @Test func anEmptyOrEnormousScreenLeavesNothing() {
        defer { try? FileManager.default.removeItem(at: folder) }
        SavedScreens.write("one", for: "i-1", in: folder)
        SavedScreens.write("", for: "i-1", in: folder)
        #expect(SavedScreens.read("i-1", in: folder) == nil)
        SavedScreens.write(String(repeating: "x", count: 2_000_001), for: "i-1", in: folder)
        #expect(SavedScreens.read("i-1", in: folder) == nil)
    }

    @Test func onlyTerminalsThatAreStillThereKeepTheirs() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        for id in ["i-1", "i-2"] { SavedScreens.write(id, for: id, in: folder) }
        SavedScreens.write("out", for: "../i-3", in: folder)
        SavedScreens.removeAll(except: ["i-2"], in: folder)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["i-2.screen"])
    }
}
