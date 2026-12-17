import Foundation

/// Files dragged from one folder of the explorer to another. Nothing is ever replaced: a name that's taken
/// where it's going stays where it is.
public enum FileMoving {
    public struct Move: Equatable, Sendable {
        public var from: String
        public var to: String
        public init(from: String, to: String) {
            self.from = from
            self.to = to
        }
        public var back: Move { Move(from: to, to: from) }
    }

    public enum Problem: Error, Equatable, CustomStringConvertible {
        case intoItself(String)
        case taken(String, folder: String)
        case failed(String, String)

        public var description: String {
            switch self {
            case .intoItself(let name): String(localized: "\(name) can't go inside itself.")
            case .taken(let name, let folder): String(localized: "\(folder) already has \(name).")
            case .failed(let name, let reason): "\(name): \(reason)"
            }
        }
    }

    /// What dropping these on a folder comes to: not what's there already, and not what's inside something
    /// else being moved, which goes with it.
    public static func plan(_ sources: [String], into folder: String) -> (moves: [Move], problems: [Problem]) {
        // As they're written: `standardizingPath` makes `/private/tmp` into `/tmp`, which is another path to an open
        // tab and to a server's connection.
        func plain(_ path: String) -> String { path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path }
        let destination = plain(folder)
        let paths = Array(NSOrderedSet(array: sources.map(plain))) as? [String] ?? []
        var moves: [Move] = []
        var problems: [Problem] = []
        for path in paths where !paths.contains(where: { path.hasPrefix($0 + "/") }) {
            let name = (path as NSString).lastPathComponent
            if destination == path || destination.hasPrefix(path + "/") {
                problems.append(.intoItself(name))
            } else if (path as NSString).deletingLastPathComponent != destination {
                moves.append(Move(from: path, to: (destination as NSString).appendingPathComponent(name)))
            }
        }
        return (moves, problems)
    }

    public static func taken(_ move: Move) -> Problem {
        .taken((move.to as NSString).lastPathComponent, folder: ((move.to as NSString).deletingLastPathComponent as NSString).lastPathComponent)
    }

    public static func perform(_ moves: [Move], fileManager: FileManager = .default) -> (moved: [Move], problems: [Problem]) {
        var moved: [Move] = []
        var problems: [Problem] = []
        for move in moves {
            // A link that leads nowhere has its name too, and `fileExists` follows links.
            guard (try? fileManager.attributesOfItem(atPath: move.to)) == nil else {
                problems.append(taken(move))
                continue
            }
            do {
                try fileManager.moveItem(atPath: move.from, toPath: move.to)
                moved.append(move)
            } catch {
                problems.append(.failed((move.from as NSString).lastPathComponent, error.localizedDescription))
            }
        }
        return (moved, problems)
    }

    /// The same on a server, as a script for one move. It fails with this status when the name is taken.
    public static let takenStatus: Int32 = 17
    public static func script(from: String, to: String) -> String {
        let target = ShellQuote.quote(to)
        return "if [ -e \(target) ] || [ -L \(target) ]; then exit \(takenStatus); fi; mv -- \(ShellQuote.quote(from)) \(target)"
    }
}
