import AppKit
import SwiftUI

extension Color {
    static let voxaPink = Color(red: 255.0 / 255.0, green: 46.0 / 255.0, blue: 147.0 / 255.0)
    static let voxaPinkLight = Color(red: 255.0 / 255.0, green: 122.0 / 255.0, blue: 184.0 / 255.0)
    static let voxaPinkDeep = Color(red: 179.0 / 255.0, green: 18.0 / 255.0, blue: 95.0 / 255.0)
    static let voxaInk = Color(red: 0.10, green: 0.03, blue: 0.07)
    static let voxaCard = Color.white.opacity(0.075)
    static let voxaCardHover = Color.white.opacity(0.11)
    static let voxaHairline = Color.white.opacity(0.11)
    static let voxaDanger = Color(red: 1.0, green: 0.42, blue: 0.42)
    static let voxaAmber = Color(red: 1.0, green: 0.76, blue: 0.32)
    static let voxaMint = Color(red: 0.20, green: 0.92, blue: 0.67)

    static let voxaAccentGradient = LinearGradient(
        colors: [.voxaPinkLight, .voxaPink, .voxaPinkDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let voxaSignalGradient = LinearGradient(
        colors: [.voxaPinkLight, .voxaPink],
        startPoint: .leading,
        endPoint: .trailing
    )
}

extension Font {
    /// Bundled Hooey display face, shared with Viper, Toadboard and Gator.
    static func voxaTitle(_ size: CGFloat) -> Font {
        .custom("HooeyDEMO-Regular", size: size)
    }
}

struct BrandMark: View {
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color.voxaAccentGradient)
                .shadow(color: Color.voxaPink.opacity(0.32), radius: size * 0.16, y: size * 0.06)
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [Color.white.opacity(0.55), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1
                )
            HStack(spacing: size * 0.07) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(Color.voxaInk)
                        .frame(width: size * 0.075, height: size * [0.20, 0.38, 0.20][i])
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Viper/Toadboard-style ambient colour wash behind the glass panel.
struct VoxaAmbience: View {
    var style: VoxaBackgroundStyle = .pink

    var body: some View {
        ZStack {
            switch style {
            case .pink:
                RadialGradient(colors: [Color.voxaPinkLight.opacity(0.18), .clear], center: .topLeading, startRadius: 10, endRadius: 420)
                RadialGradient(colors: [Color.voxaPink.opacity(0.08), .clear], center: .center, startRadius: 20, endRadius: 460)
                RadialGradient(colors: [Color.voxaPinkDeep.opacity(0.20), .clear], center: .bottomTrailing, startRadius: 10, endRadius: 470)
            case .colorless:
                RadialGradient(colors: [Color.white.opacity(0.07), .clear], center: .topLeading, startRadius: 10, endRadius: 300)
                RadialGradient(colors: [Color.white.opacity(0.04), .clear], center: .bottomTrailing, startRadius: 10, endRadius: 330)
            }
        }
        .allowsHitTesting(false)
    }
}

extension View {
    /// Soft glass card used for rows, sections and panels inside the main glass surface.
    func voxaCard(cornerRadius: CGFloat = 18, hovering: Bool = false) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: hovering
                                ? [Color.white.opacity(0.145), Color.white.opacity(0.085)]
                                : [Color.white.opacity(0.095), Color.white.opacity(0.055)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(hovering ? 0.28 : 0.17), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }

    func voxaSectionCard(cornerRadius: CGFloat = 22) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.11), Color.white.opacity(0.055)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.22), Color.white.opacity(0.07)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
    }

    func voxaField(cornerRadius: CGFloat = 12) -> some View {
        self
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.black.opacity(0.24))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
    }
}

/// Small uppercase tracked label matching Viper's metric captions.
struct VoxaCaption: View {
    let text: String
    var opacity: Double = 0.42
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 8.5, weight: .bold, design: .rounded))
            .tracking(1.4)
            .foregroundStyle(.white.opacity(opacity))
    }
}

/// Tinted capsule/circle chrome with a soft fill, matching stroke and press scale.
struct VoxaTintedButtonStyle: ButtonStyle {
    var tint: Color = .white
    var compact = false
    var iconOnly = false
    var active = false

    private var isNeutral: Bool { tint == .white }

    func makeBody(configuration: Configuration) -> some View {
        let chrome = configuration.label
            .font(.system(size: compact ? 11 : 11.5, weight: .bold, design: .rounded))
            .foregroundStyle(active ? Color.voxaInk : Color.white.opacity(configuration.isPressed ? 0.75 : 0.96))

        Group {
            if iconOnly {
                chrome.labelStyle(.iconOnly).frame(width: 32, height: 32)
            } else {
                chrome.labelStyle(.titleAndIcon)
                    .padding(.horizontal, compact ? 10 : 13)
                    .padding(.vertical, compact ? 6 : 8)
            }
        }
        .background(
            Capsule().fill(
                active ? AnyShapeStyle(Color.voxaPink)
                    : AnyShapeStyle(tint.opacity(isNeutral ? 0.17 : 0.34))
            )
        )
        .overlay(
            Capsule().strokeBorder(
                active ? Color.white.opacity(0.35) : tint.opacity(isNeutral ? 0.36 : 0.78),
                lineWidth: 1
            )
        )
        .scaleEffect(configuration.isPressed ? 0.96 : 1)
        .animation(.snappy(duration: 0.14), value: configuration.isPressed)
    }
}

/// Prominent pink capsule for the primary action (copy latest, add, paste).
struct VoxaPrimaryButtonStyle: ButtonStyle {
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: compact ? 11 : 12, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 11 : 15)
            .padding(.vertical, compact ? 6 : 9)
            .background(
                Capsule().fill(configuration.isPressed ? Color.voxaPinkDeep : Color.voxaPink)
            )
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.32), lineWidth: 1))
            .shadow(color: Color.voxaPink.opacity(configuration.isPressed ? 0.18 : 0.34), radius: 9, y: 3)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.snappy(duration: 0.14), value: configuration.isPressed)
    }
}

struct VoxaCircleButtonStyle: ButtonStyle {
    var active = false
    var tint: Color = .white
    func makeBody(configuration: Configuration) -> some View {
        VoxaCircleButtonBody(configuration: configuration, active: active, tint: tint)
    }
}

private struct VoxaCircleButtonBody: View {
    let configuration: VoxaCircleButtonStyle.Configuration
    let active: Bool
    let tint: Color
    @State private var hovering = false

    var body: some View {
        configuration.label
            .font(.system(size: 12.5, weight: .bold))
            .foregroundStyle(active ? Color.voxaInk : .white.opacity(0.94))
            .frame(width: 32, height: 32)
            .background(
                Circle().fill(active ? AnyShapeStyle(Color.voxaPink) : AnyShapeStyle(tint.opacity(0.17)))
            )
            .overlay(
                Circle().strokeBorder(active ? Color.white.opacity(0.35) : tint.opacity(0.36), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(hovering ? 0.18 : 0), radius: 8, y: 2)
            .scaleEffect(configuration.isPressed ? 0.94 : (hovering ? 1.04 : 1))
            .animation(.snappy(duration: 0.16), value: hovering)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}

/// Compact capsule segmented control used for engine and mode selection.
struct VoxaSegmentedPicker<Option: Hashable>: View {
    let options: [Option]
    let selection: Option
    let title: (Option) -> String
    let onSelect: (Option) -> Void

    var body: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(options, id: \.self) { option in
                    let selected = option == selection
                    Button { onSelect(option) } label: {
                        Text(title(option))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(selected ? Color.voxaInk : Color.white.opacity(0.64))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background {
                                if selected { Capsule().fill(Color.voxaPink) }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .glassEffect(.regular, in: Capsule())
        }
    }
}

struct VoxaSectionLabel: View {
    let text: String
    var body: some View {
        VoxaCaption(text: text, opacity: 0.5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct VoxaToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.94))
                Text(detail)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.46))
            }
            Spacer(minLength: 6)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(.voxaPink)
                .controlSize(.small)
        }
    }
}

struct TimeAgo {
    static func string(_ date: Date, now: Date = Date()) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 5 { return "Just now" }
        if seconds < 60 { return "\(seconds)s ago" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m ago" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h ago" }
        let days = hours / 24
        if days == 1 { return "Yesterday" }
        if days < 7 { return "\(days)d ago" }
        return date.formatted(date: .abbreviated, time: .omitted)
    }
}
