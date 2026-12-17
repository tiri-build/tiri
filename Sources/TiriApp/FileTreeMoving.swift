import AppKit
import TiriCore

/// Rows dragged onto another folder of the explorer move there, as in Finder and VS Code. With ⌥ they're copied.
/// Open tabs follow their files, and the note that says what moved can put it back.
extension FileTreeController {
    /// What letting go on this folder would do, for rows dragged from this explorer. Nothing for a root, or when
    /// nothing would move.
    func moveOperation(_ info: NSDraggingInfo, onto folder: FileNode) -> NSDragOperation {
        let paths = draggedPaths(info)
        guard !paths.isEmpty else { return [] }
        // ⌥ leaves only copying.
        guard info.draggingSourceOperationMask.contains(.move) else { return .copy }
        guard !paths.contains(where: { path in roots.contains { $0.path == path } }) else { return [] }
        return FileMoving.plan(paths, into: folder.path).moves.isEmpty ? [] : .move
    }

    func draggedPaths(_ info: NSDraggingInfo) -> [String] {
        (info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []).map(\.path)
    }

    func move(_ paths: [String], into folder: FileNode) {
        let plan = FileMoving.plan(paths, into: folder.path)
        perform(plan.moves, problems: plan.problems, undoing: false)
    }

    private func perform(_ moves: [FileMoving.Move], problems early: [FileMoving.Problem], undoing: Bool) {
        Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) { Self.carryOut(moves) }.value
            guard let self else { return }
            for move in result.moved {
                self.model?.fileRenamed(from: move.from, to: move.to)
                self.keepExpansion(from: move.from, to: move.to)
            }
            self.refresh(around: result.moved)
            for move in result.moved { self.reveal(path: move.to, expand: false, quiet: true) }
            if !result.moved.isEmpty { self.select(paths: result.moved.map(\.to)) }
            self.say(result.moved, problems: early + result.problems, undoing: undoing)
        }
    }

    nonisolated private static func carryOut(_ moves: [FileMoving.Move]) -> (moved: [FileMoving.Move], problems: [FileMoving.Problem]) {
        guard let first = moves.first else { return ([], []) }
        guard let connection = RemoteRegistry.shared.connection(forLocal: first.to) else {
            // Moving only the copy that's here would look as if the server had done it.
            guard !first.to.hasPrefix(RemoteMirror.root + "/") else {
                return ([], moves.map { .failed(($0.from as NSString).lastPathComponent, String(localized: "Not connected.")) })
            }
            return FileMoving.perform(moves)
        }
        var moved: [FileMoving.Move] = []
        var problems: [FileMoving.Problem] = []
        for move in moves {
            let name = (move.from as NSString).lastPathComponent
            guard let from = connection.map.remote(move.from), let to = connection.map.remote(move.to),
                  let result = connection.run(FileMoving.script(from: from, to: to), timeout: 60) else {
                problems.append(.failed(name, String(localized: "Not connected.")))
                continue
            }
            if result.succeeded {
                connection.follow(from: from, to: to)
                connection.refresh([from, to])
                moved.append(move)
            } else if result.status == FileMoving.takenStatus {
                problems.append(FileMoving.taken(move))
            } else {
                let reason = result.errorText.trimmingCharacters(in: .whitespacesAndNewlines)
                problems.append(.failed(name, reason.isEmpty ? String(localized: "The server said no.") : reason))
            }
        }
        return (moved, problems)
    }

    /// The folders things left and arrived in, each read again once.
    private func refresh(around moves: [FileMoving.Move]) {
        let folders = Set(moves.flatMap { [$0.from, $0.to] }.map { ($0 as NSString).deletingLastPathComponent })
        for folder in folders.sorted() {
            if let node = findLoaded(folder) { refreshNow(node) }
        }
    }

    private func say(_ moved: [FileMoving.Move], problems: [FileMoving.Problem], undoing: Bool) {
        if let problem = problems.first {
            let title = problems.count == 1 ? String(localized: "Couldn't move that") : String(localized: "Couldn't move \(problems.count) of those")
            model?.showToast(title: title, detail: problem.description, symbol: "exclamationmark.triangle", tint: .orange)
        }
        guard !undoing, let first = moved.first else { return }
        let folder = ((first.to as NSString).deletingLastPathComponent as NSString).lastPathComponent
        let title = moved.count == 1 ? String(localized: "Moved \((first.to as NSString).lastPathComponent) to \(folder)") : String(localized: "Moved \(moved.count) items to \(folder)")
        model?.showToast(title: title, detail: nil, symbol: "folder", tint: .secondary, actionTitle: String(localized: "Undo")) { [weak self] in
            // Last first, so that anything that moved out of a folder that also moved finds it back.
            self?.perform(moved.reversed().map(\.back), problems: [], undoing: true)
        }
    }
}

extension AppModel {
    /// What's typed and not saved goes with a file that's been moved or renamed, under the tab's own id.
    func moveUnsavedEdits(of id: ItemID) {
        guard controllers[id]?.isDirty == true, controllers[id]?.keepUnsavedEdits() == true, var edit = UnsavedEdits.read(id),
              case .file(let spec)? = anyItem(id)?.content else { return }
        edit.path = spec.path
        try? UnsavedEdits.write(edit, for: id)
    }
}
