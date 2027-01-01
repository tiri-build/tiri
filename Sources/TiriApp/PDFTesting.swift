import AppKit
import PDFKit
import TiriCore

/// A PDF that changes while its text is being dragged over, in Tiri's own viewer, for a test copy.
enum PDFTesting {
    /// A hidden app gets no gestures, so this window doesn't hide with it. It's far off every screen and takes no real clicks.
    /// It stays once it's made: with Tiri's own window hidden, its going away is the last window closing, and Tiri quits.
    @MainActor private static let window: NSWindow = {
        let window = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 700, height: 800), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.canHide = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.stationary, .ignoresCycle]
        return window
    }()

    @MainActor
    static func changeDuringDrag(_ request: ControlRequest) async throws -> JSONValue {
        guard AppModel.isTestCopy else { throw ControlHandler.ControlFailure("Only for a test copy.") }
        guard let path = request.args["path"]?.stringValue, let new = request.args["new"]?.stringValue else { throw ControlHandler.ControlFailure("Which files?") }
        let controller = PDFController(itemID: "i-pdftest", spec: FileSpec(path: path), model: .shared)
        controller.view.frame = NSRect(x: 0, y: 0, width: 700, height: 800)
        window.contentView = controller.view
        window.orderFrontRegardless()
        defer {
            controller.teardown()
            window.contentView = NSView()
        }
        func wait(_ milliseconds: Int) async throws { try await Task.sleep(for: .milliseconds(milliseconds)) }
        func send(_ type: NSEvent.EventType, _ step: Int) async throws {
            let point = NSPoint(x: 150 + step * 10, y: 600 - step * 5)
            guard let event = NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                 windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                                                 pressure: type == .leftMouseUp ? 0 : 1) else { return }
            NSApp.postEvent(event, atStart: false)
            try await wait(12)
        }
        func shown() -> JSONValue {
            .string(controller.pdfView.document?.page(at: 0)?.string?.split(separator: " ").first.map(String.init) ?? "")
        }
        try await wait(800)
        try await send(.leftMouseDown, 0)
        for step in 1...30 { try await send(.leftMouseDragged, step) }
        let selected = controller.pdfView.currentSelection?.string?.count ?? 0
        try Data(contentsOf: URL(fileURLWithPath: new)).write(to: URL(fileURLWithPath: path), options: .atomic)
        // Still moving as it changes: it's the next move after a reload that crashed.
        for step in 0..<80 { try await send(.leftMouseDragged, 31 + step % 10) }
        let during = shown()
        try await send(.leftMouseUp, 40)
        try await wait(500)
        return .object(["selected": .int(selected), "during": during, "after": shown()])
    }
}
