import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: DictationStore

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if !store.permissionOK {
                    permissionBanner
                } else if !store.engineOK {
                    engineBanner
                }
                hero
                modeRow
                usageCard
                statsRow
                if !store.history.isEmpty {
                    VoxaSectionLabel(text: "Latest")
                        .padding(.top, 4)
                    ForEach(store.history.prefix(3)) { entry in
                        HistoryEntryCard(entry: entry)
                    }
                }
            }
            .padding(.bottom, 4)
        }
        .scrollIndicators(.never)
    }

    private var permissionBanner: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle().fill(Color.voxaAmber.opacity(0.20))
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color.voxaAmber)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(store.accessibilityReady ? "One more permission" : "One step left")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.95))
                Text(store.accessibilityReady
                     ? "Allow Input Monitoring so Voxa can hear \(store.keyLabel)."
                     : "Allow Accessibility so Voxa can hear \(store.keyLabel) and paste for you.")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            Button {
                store.requestMissingPermission()
            } label: {
                Label(store.accessibilityReady ? "Open Input Monitoring" : "Open Accessibility", systemImage: "gear")
            }
            .buttonStyle(VoxaPrimaryButtonStyle(compact: true))

            Button("Recheck") {
                store.refreshPermissions()
            }
            .buttonStyle(VoxaTintedButtonStyle(compact: true))
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.voxaAmber.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.voxaAmber.opacity(0.34), lineWidth: 1)
        )
    }

    private var engineBanner: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle().fill(Color.voxaPink.opacity(0.20))
                Image(systemName: "key.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.voxaPink)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(store.cfg.engine == .groq ? "Add your Groq key" : "Set your local Whisper command")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.95))
                Text(store.cfg.engine == .groq
                     ? "Free at console.groq.com → API Keys. Stored only on this Mac."
                     : "Point Settings at any command that prints a transcript.")
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 6)

            Button {
                store.page = .settings
            } label: {
                Label("Open Settings", systemImage: "gearshape")
            }
            .buttonStyle(VoxaPrimaryButtonStyle(compact: true))
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.voxaPink.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.voxaPink.opacity(0.34), lineWidth: 1)
        )
    }

    private var hero: some View {
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                talkButton

                VStack(alignment: .leading, spacing: 5) {
                    Text(store.stateText)
                        .font(.system(size: 27, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white.opacity(0.97))
                        .contentTransition(.opacity)
                    Text(store.liveText)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.56))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            waveform
        }
        .padding(18)
        .voxaSectionCard(cornerRadius: 24)
    }

    private var talkButton: some View {
        Button {
            store.toggleByButton()
        } label: {
            ZStack {
                Circle()
                    .fill(
                        store.phase == .recording
                            ? AnyShapeStyle(LinearGradient(colors: [Color.white, Color(red: 1, green: 0.89, blue: 0.95)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            : AnyShapeStyle(Color.voxaAccentGradient)
                    )
                Circle()
                    .strokeBorder(Color.white.opacity(0.40), lineWidth: 1)
                Image(systemName: store.phase == .recording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(store.phase == .recording ? Color.voxaPink : .white)
                    .symbolEffect(.pulse, isActive: store.phase == .recording)
            }
            .frame(width: 96, height: 96)
            .shadow(
                color: Color.voxaPink.opacity(store.phase == .recording ? 0.55 : 0.38),
                radius: store.phase == .recording ? 26 : 18,
                y: 6
            )
            .opacity(store.phase == .busy ? 0.7 : 1)
            .scaleEffect(store.phase == .recording ? 1.03 : 1)
            .animation(.snappy(duration: 0.22), value: store.phase)
        }
        .buttonStyle(.plain)
        .help(store.phase == .recording ? "Stop dictation" : "Start dictation")
        .accessibilityLabel(store.phase == .recording ? "Stop dictation" : "Start dictation")
    }

    private var waveform: some View {
        HStack(alignment: .center, spacing: 3) {
            ForEach(Array(store.levels.enumerated()), id: \.offset) { _, level in
                Capsule()
                    .fill(store.phase == .recording ? AnyShapeStyle(Color.voxaSignalGradient) : AnyShapeStyle(Color.white.opacity(store.phase == .busy ? 0.34 : 0.20)))
                    .frame(maxWidth: .infinity)
                    .frame(height: max(3, 3 + level * 34))
            }
        }
        .frame(height: 40)
        .animation(.linear(duration: 0.05), value: store.levels)
    }

    private var modeRow: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(DictationMode.allCases) { mode in
                    Button {
                        store.cfg.mode = mode
                    } label: {
                        Text(mode.name)
                    }
                    .buttonStyle(VoxaTintedButtonStyle(tint: store.cfg.mode == mode ? .voxaPink : .white, compact: true, active: store.cfg.mode == mode))
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.never)
    }

    private var usageCard: some View {
        VStack(spacing: 9) {
            usageRow(label: "Last hour", secs: store.usageHour, limit: 7200)
            usageRow(label: "Last 24 hours", secs: store.usageDay, limit: 28800)
            VoxaCaption(text: "Groq free-tier audio limit · 7,200 s/hour · 28,800 s/day", opacity: 0.34)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .voxaCard(cornerRadius: 18)
    }

    private func usageRow(label: String, secs: Double, limit: Double) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.54))
                .frame(width: 88, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.28))
                    Capsule()
                        .fill(secs / limit >= 0.8 ? AnyShapeStyle(Color.voxaDanger) : AnyShapeStyle(Color.voxaSignalGradient))
                        .frame(width: max(0, min(1, secs / limit)) * geo.size.width)
                        .shadow(color: Color.voxaPink.opacity(0.4), radius: 4)
                }
            }
            .frame(height: 7)
            Text("\(formatSecs(secs)) / \(formatSecs(limit))")
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.55))
                .monospacedDigit()
                .frame(width: 118, alignment: .trailing)
        }
        .frame(height: 18)
    }

    private func formatSecs(_ s: Double) -> String {
        s >= 60 ? String(format: "%.1f min", s / 60) : "\(Int(s.rounded())) s"
    }

    private var statsRow: some View {
        HStack(spacing: 10) {
            stat(value: "\(store.wordsThisWeek)", label: "Words this week")
            stat(value: "\(store.avgWPM)", label: "Avg words / min")
            stat(value: savedLabel, label: "Saved vs typing")
            stat(value: "\(store.history.count)", label: "Dictations")
        }
    }

    private var savedLabel: String {
        let mins = store.minutesSaved
        return mins >= 60 ? String(format: "%.1fh", mins / 60) : "\(Int(mins.rounded()))m"
    }

    private func stat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.95))
                .monospacedDigit()
            VoxaCaption(text: label, opacity: 0.40)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .voxaCard(cornerRadius: 16)
    }
}

struct HistoryEntryCard: View {
    let entry: HistoryEntry
    @EnvironmentObject var store: DictationStore
    @State private var hovering = false
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(entry.out)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 8) {
                VoxaCaption(text: "\(entry.mode.name) · \(TimeAgo.string(entry.t)) · \(entry.words) words", opacity: 0.36)
                Spacer(minLength: 4)
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(entry.out, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { copied = false }
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(VoxaTintedButtonStyle(compact: true))
                Button {
                    store.deleteHistory(entry)
                } label: {
                    Image(systemName: "xmark")
                        .accessibilityLabel("Delete")
                }
                .buttonStyle(VoxaTintedButtonStyle(tint: .voxaDanger, compact: true, iconOnly: true))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .voxaCard(cornerRadius: 16, hovering: hovering)
        .onHover { hovering = $0 }
    }
}
