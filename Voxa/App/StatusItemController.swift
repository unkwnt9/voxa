import AppKit

@MainActor
final class StatusItemController: NSObject {
    private let statusItem: NSStatusItem
    private let store: DictationStore
    var openWindow: (() -> Void)?

    init(store: DictationStore) {
        self.store = store
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        if let button = statusItem.button {
            button.image = Self.makeIcon()
            button.image?.isTemplate = true
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "Voxa — hold \(store.keyLabel) to dictate"
            button.setAccessibilityLabel("Voxa")
        }
    }

    func refresh() {
        statusItem.button?.toolTip = "Voxa — \(store.statusLabel)"
    }

    @objc private func clicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showContextMenu()
        } else {
            openWindow?()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        let open = NSMenuItem(title: "Open Voxa", action: #selector(menuOpen(_:)), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Voxa", action: #selector(menuQuit(_:)), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpen(_ sender: Any?) { openWindow?() }
    @objc private func menuQuit(_ sender: Any?) { NSApp.terminate(nil) }

    // MARK: - Icon

    /// Template version of the BrandMark's three-bar waveform, using the same
    /// bar width, spacing and height ratios so the menu bar matches the app icon.
    static func makeIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            let tallHeight = rect.height - 3
            let shortHeight = tallHeight * 0.20 / 0.38
            let barWidth = tallHeight * 0.075 / 0.38
            let gap = tallHeight * 0.07 / 0.38
            let heights = [shortHeight, tallHeight, shortHeight]
            let totalWidth = barWidth * 3 + gap * 2
            var x = rect.midX - totalWidth / 2

            NSColor.black.setFill()
            for height in heights {
                let barRect = NSRect(
                    x: x,
                    y: rect.midY - height / 2,
                    width: barWidth,
                    height: height
                )
                NSBezierPath(
                    roundedRect: barRect,
                    xRadius: barWidth / 2,
                    yRadius: barWidth / 2
                ).fill()
                x += barWidth + gap
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
