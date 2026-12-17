import Foundation
import Testing
@testable import TiriCore

/// Going up from something that isn't a path on this Mac never reaches `/`, and used to never stop.
@Suite struct GitPathTests {
    @Test(.timeLimit(.minutes(1))) func whatIsNotAnAbsolutePathComesBackAsItIs() {
        for path in ["", "notes.md", "missing/folder/notes.md", "https://example.com/a/b", "~/nothing"] {
            #expect(Git.real(path) == path)
        }
        #expect(Git.real("/nowhere-\(UUID().uuidString)/a/b").hasSuffix("/a/b"))
        #expect(Git.repositoryRoot(of: "missing/folder") == nil)
    }
}
