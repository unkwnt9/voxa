import AppKit
import Combine
import SwiftUI

final class OverlayPillPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class OverlayPanelController {
    private let panel: OverlayPillPanel
    private var cancellables = Set<AnyCancellable>()

    init(store: DictationStore) {
        let size = NSSize(width: 248, height: 128)
        let panel = OverlayPillPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.panel = panel
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true

        let hosting = NSHostingView(rootView: OverlayPillView(store: store))
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        hosting.sizingOptions = []
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting

        store.$phase
            .receive(on: RunLoop.main)
            .sink { [weak self] phase in
                self?.update(phase: phase)
            }
            .store(in: &cancellables)
    }

    private func update(phase: Phase) {
        if phase == .idle {
            panel.orderOut(nil)
        } else {
            position()
            panel.orderFrontRegardless()
        }
    }

    private func position() {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return }
        let size = panel.frame.size
        let x = visible.midX - size.width / 2
        let y = visible.minY + 4
        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
    }
}

struct OverlayPillView: View {
    @ObservedObject var store: DictationStore

    var body: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle()
                    .fill(iconFill)
                    .shadow(color: store.phase == .recording ? Color.voxaPink.opacity(0.45) : .clear, radius: 10, y: 3)
                HStack(spacing: 1.4) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule()
                            .fill(store.phase == .recording ? Color.voxaInk : Color.white.opacity(0.72))
                            .frame(width: 2.4, height: [4, 8, 4][i])
                    }
                }
            }
            .frame(width: 26, height: 26)

            HStack(alignment: .center, spacing: 4) {
                ForEach(Array(store.levels.suffix(9).enumerated()), id: \.offset) { _, level in
                    Capsule()
                        .fill(store.phase == .recording ? AnyShapeStyle(Color.voxaSignalGradient) : AnyShapeStyle(Color.white.opacity(0.45)))
                        .frame(width: 4, height: max(4, 4 + level * 20))
                        .shadow(color: store.phase == .recording ? Color.voxaPink.opacity(0.45) : .clear, radius: 4)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 26)
        }
        .padding(.horizontal, 12)
        .frame(width: 156, height: 44)
        .contentShape(Capsule())
        .glassEffect(
            .regular
                .interactive()
                .tint(store.phase == .recording ? Color.voxaPink.opacity(0.26) : nil),
            in: Capsule()
        )
        // Light catching the glass so the pill reads as Liquid Glass over dark windows and wallpapers too.
        .overlay {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.28), Color.white.opacity(0.08), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)
        }
        .overlay {
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.62), Color.white.opacity(0.14), Color.white.opacity(0.32)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
        .shadow(color: store.phase == .recording ? Color.voxaPink.opacity(0.30) : Color.black.opacity(0.32), radius: 13, y: 6)
        .animation(.snappy(duration: 0.14), value: store.levels)
        // Generous transparent margin so the shadow fades inside the panel instead of clipping into a box.
        .frame(width: 248, height: 128)
    }

    private var iconFill: AnyShapeStyle {
        if store.phase == .recording {
            return AnyShapeStyle(LinearGradient(colors: [.voxaPinkLight, .voxaPink, .voxaPinkDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        return AnyShapeStyle(Color.white.opacity(0.18))
    }
}
