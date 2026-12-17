import AppKit
import TiriCore

/// A picture of this copy's own window, for an agent that changed how something looks and has to see it.
/// The window's own views draw it, so macOS is never asked for permission to record the screen. Test copies
/// only: the real app's window belongs to the person using it.
extension AppModel {
    func windowShot(_ request: ControlRequest) async -> ControlResponse {
        guard AppModel.isTestCopy else {
            return .failure(id: request.id, "Only for a test copy. `tiri change look` takes a picture of the copy built from a change.")
        }
        guard let window, let content = window.contentView else { return .failure(id: request.id, "There's no window to take a picture of.") }
        let folder = (RemoteMirror.root as NSString).deletingLastPathComponent + "/Screenshots"
        let path = request.args["path"]?.stringValue ?? folder + "/window-\(Int(Date().timeIntervalSince1970 * 1000)).png"
        // Glass draws nothing into a picture and turns the words on it black, so it's solid for as long as this takes.
        let display = AccessibilityDisplay.shared, pretended = display.pretendedForTest
        display.pretendForTest((pretended + ["transparency"]).joined(separator: ","))
        defer { display.pretendForTest(pretended.isEmpty ? "none" : pretended.joined(separator: ",")) }
        // Terminals take that as a change of settings, drawing on the graphics chip again, so it comes before they're asked not to.
        try? await Task.sleep(for: .milliseconds(50))
        // A terminal drawn by the graphics chip keeps its text in a layer no view can draw from. The CPU draws
        // the same text where the picture can see it, so it's used for as long as the picture takes.
        let onMetal = terminalControllers.filter { $0.terminalView.isUsingMetalRenderer }
        // A window nobody can see is never asked for a frame, so what each terminal would draw is brought up to date first.
        for terminal in onMetal { terminal.terminalView.drawMetalFrameNow() }
        for terminal in onMetal { try? terminal.terminalView.setUseMetal(false) }
        content.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        try? await Task.sleep(for: .milliseconds(250))
        // The window's picture leaves terminals' text out, so each terminal draws its own for its place in it.
        let texts = terminalControllers.compactMap { terminal -> (view: NSView, image: NSImage)? in
            let view = terminal.terminalView
            guard view.window === window, !view.isHiddenOrHasHiddenAncestor, view.bounds.width > 1, view.bounds.height > 1,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
            view.cacheDisplay(in: view.bounds, to: rep)
            let text = NSImage(size: view.bounds.size)
            text.addRepresentation(rep)
            return (view, text)
        }
        let taken: NSImage? = await withCheckedContinuation { continuation in
            WindowPicture.take(CGRect(origin: .zero, size: content.bounds.size), of: window, drawn: texts) { image in
                nonisolated(unsafe) let shot = image
                continuation.resume(returning: shot)
            }
        }
        for terminal in onMetal { try? terminal.terminalView.setUseMetal(true) }
        guard let image = taken, let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            return .failure(id: request.id, "Couldn't take a picture of the window.")
        }
        do {
            try FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            try png.write(to: URL(fileURLWithPath: path), options: .atomic)
        } catch {
            return .failure(id: request.id, "Couldn't write the picture to \(path): \(error.localizedDescription)")
        }
        return .success(id: request.id, .object(["path": .string(path), "width": .int(bitmap.pixelsWide), "height": .int(bitmap.pixelsHigh)]))
    }
}
