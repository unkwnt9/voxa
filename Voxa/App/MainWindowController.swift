import AppKit
import SwiftUI

@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    let window: NSWindow
    var onClose: (() -> Void)?

    private let trafficLightOffset = CGPoint(x: 14, y: -6)
    private var trafficLightBaseFrames: [NSWindow.ButtonType: CGRect] = [:]

    init(store: DictationStore) {
        let contentRect = NSRect(x: 0, y: 0, width: 960, height: 700)
        let window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        self.window = window

        window.title = "Voxa"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 820, height: 600)
        window.collectionBehavior = [.fullScreenPrimary]
        window.animationBehavior = .documentWindow
        window.tabbingMode = .disallowed

        let container = NSView(frame: contentRect)
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.clear.cgColor
        container.autoresizingMask = [.width, .height]

        let hosting = NSHostingView(rootView: RootView().environmentObject(store))
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]
        hosting.sizingOptions = []
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        container.addSubview(hosting)

        Self.installDragRegions(in: container, size: contentRect.size)

        window.contentView = container
        super.init()
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("VoxaMainWindow")
    }

    var isVisible: Bool { window.isVisible }

    func show() {
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { [weak self] in self?.applyTrafficLightOffset() }
    }

    private static func installDragRegions(in container: NSView, size: CGSize) {
        let topHeight: CGFloat = 32
        let topInset: CGFloat = 4
        let sideWidth: CGFloat = 12
        let sideInset: CGFloat = 4
        let bottomHeight: CGFloat = 8
        let bottomInset: CGFloat = 4

        let regions: [(NSRect, NSView.AutoresizingMask)] = [
            (NSRect(x: 0, y: size.height - topInset - topHeight, width: size.width, height: topHeight), [.width, .minYMargin]),
            (NSRect(x: sideInset, y: bottomInset + bottomHeight, width: sideWidth, height: size.height - topInset - topHeight - bottomInset - bottomHeight), [.height, .maxXMargin]),
            (NSRect(x: size.width - sideInset - sideWidth, y: bottomInset + bottomHeight, width: sideWidth, height: size.height - topInset - topHeight - bottomInset - bottomHeight), [.height, .minXMargin]),
            (NSRect(x: 0, y: bottomInset, width: size.width, height: bottomHeight), [.width, .maxYMargin])
        ]
        for (rect, mask) in regions {
            let dragView = WindowDragView(frame: rect)
            dragView.autoresizingMask = mask
            container.addSubview(dragView)
        }
    }

    private func applyTrafficLightOffset() {
        for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = window.standardWindowButton(type) else { continue }
            if trafficLightBaseFrames[type] == nil { trafficLightBaseFrames[type] = button.frame }
            guard let base = trafficLightBaseFrames[type] else { continue }
            button.frame = base.offsetBy(dx: trafficLightOffset.x, dy: trafficLightOffset.y)
        }
    }

    func windowDidBecomeKey(_ notification: Notification) { applyTrafficLightOffset() }
    func windowDidResize(_ notification: Notification) { applyTrafficLightOffset() }
    func windowDidEndLiveResize(_ notification: Notification) { applyTrafficLightOffset() }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        window.orderOut(nil)
        onClose?()
        return false
    }
}

final class WindowDragView: NSView {
    private var startWindowOrigin: CGPoint?
    private var startMouseLocation: CGPoint?

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        if event.clickCount == 2 {
            window.performZoom(nil)
            return
        }
        startWindowOrigin = window.frame.origin
        startMouseLocation = NSEvent.mouseLocation
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let origin = startWindowOrigin, let start = startMouseLocation else { return }
        let mouse = NSEvent.mouseLocation
        window.setFrameOrigin(CGPoint(x: origin.x + (mouse.x - start.x), y: origin.y + (mouse.y - start.y)))
    }

    override func mouseUp(with event: NSEvent) {
        startWindowOrigin = nil
        startMouseLocation = nil
    }
}
