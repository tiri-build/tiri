import Foundation

/// What was on a terminal's screen, kept beside Tiri's state for after a reboot, which no program survives.
/// Only its owner can read them: a terminal shows whatever people print in it.
public enum SavedScreens {
    public static var directory: URL { TiriPaths.supportDirectory.appendingPathComponent("screens", isDirectory: true) }
    /// Enough to scroll back through, and quick to show again.
    public static let maximumRows = 2000
    private static let maximumBytes = 2_000_000

    private static func url(_ item: String, _ folder: URL) -> URL? {
        // Only Tiri's own ids make file names here.
        guard !item.isEmpty, item.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        return folder.appendingPathComponent(item + ".screen")
    }

    public static func write(_ screen: String, for item: String, in folder: URL = directory) {
        guard let url = url(item, folder) else { return }
        guard !screen.isEmpty, screen.utf8.count <= maximumBytes else { return remove(item, in: folder) }
        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        // Readable by nobody else from the moment it exists, and whole or not at all.
        let staged = folder.appendingPathComponent("." + item + "-" + UUID().uuidString)
        guard manager.createFile(atPath: staged.path, contents: Data(screen.utf8), attributes: [.posixPermissions: 0o600]) else { return }
        if rename(staged.path, url.path) != 0 { try? manager.removeItem(at: staged) }
    }

    /// The screen and when it was kept.
    public static func read(_ item: String, in folder: URL = directory) -> (screen: String, at: Date)? {
        guard let url = url(item, folder), let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        let at = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
        return (String(decoding: data, as: UTF8.self), at ?? Date())
    }

    public static func remove(_ item: String, in folder: URL = directory) {
        if let url = url(item, folder) { try? FileManager.default.removeItem(at: url) }
    }

    /// Screens of terminals that are gone, like one whose tab closed while Tiri was being killed.
    public static func removeAll(except items: Set<String>, in folder: URL = directory) {
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            if name.hasSuffix(".screen"), items.contains(String(name.dropLast(7))) { continue }
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }
}
