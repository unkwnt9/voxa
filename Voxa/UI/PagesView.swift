import AppKit
import SwiftUI

// MARK: - History

struct HistoryPage: View {
    @EnvironmentObject var store: DictationStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VoxaSectionLabel(text: "History")
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.36))
                    TextField("Search what you said", text: $store.historyQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                }
                .voxaField(cornerRadius: 11)
                .frame(width: 220)
            }

            if store.filteredHistory.isEmpty {
                emptyState(store.historyQuery.isEmpty ? "No history yet." : "No matches.")
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(store.filteredHistory) { entry in
                            HistoryEntryCard(entry: entry)
                        }
                    }
                    .padding(.bottom, 4)
                }
                .scrollIndicators(.never)
            }
        }
    }
}

func emptyState(_ text: String) -> some View {
    Text(text)
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundStyle(.white.opacity(0.42))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 40)
}

// MARK: - Style

struct StylePage: View {
    @EnvironmentObject var store: DictationStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VoxaSectionLabel(text: "How Voxa rewrites what you say")

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 8)], spacing: 8) {
                    ForEach(DictationMode.allCases) { mode in
                        Button {
                            store.cfg.mode = mode
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(mode.name)
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(store.cfg.mode == mode ? .white : .white.opacity(0.94))
                                Text(mode.detail)
                                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.46))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .topLeading)
                            .padding(12)
                            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .glassEffect(
                                .regular
                                    .interactive()
                                    .tint(store.cfg.mode == mode ? Color.voxaPink.opacity(0.30) : nil),
                                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                fieldBlock("Custom style instructions", detail: "Used when the Custom style is picked.") {
                    TextEditor(text: $store.cfg.custom)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .scrollContentBackground(.hidden)
                        .frame(height: 64)
                        .voxaField()
                }

                fieldBlock("Wake phrase name", detail: "Start with “Hey \(store.cfg.wake), …” to give a command instead of dictating. Select text first and Voxa rewrites it in place.") {
                    TextField("", text: $store.cfg.wake)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .voxaField()
                }
            }
            .padding(.bottom, 6)
        }
        .scrollIndicators(.never)
    }
}

@ViewBuilder
func fieldBlock<Content: View>(_ title: String, detail: String, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 4) {
        Text(title)
            .font(.system(size: 11.5, weight: .bold, design: .rounded))
            .foregroundStyle(.white.opacity(0.90))
        Text(detail)
            .font(.system(size: 10.5, weight: .medium, design: .rounded))
            .foregroundStyle(.white.opacity(0.44))
            .fixedSize(horizontal: false, vertical: true)
        content().padding(.top, 2)
    }
}

// MARK: - Dictionary

struct DictionaryPage: View {
    @EnvironmentObject var store: DictationStore
    @State private var newFrom = ""
    @State private var newTo = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VoxaSectionLabel(text: "Names and terms Voxa should always spell your way")

            HStack(spacing: 6) {
                TextField("Heard as (e.g. claude code)", text: $newFrom)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .voxaField()
                TextField("Write as (e.g. Claude Code)", text: $newTo)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .voxaField()
                Button {
                    let f = newFrom.trimmingCharacters(in: .whitespaces)
                    let t = newTo.trimmingCharacters(in: .whitespaces)
                    guard !f.isEmpty, !t.isEmpty else { return }
                    store.dict.insert(DictionaryItem(from: f, to: t), at: 0)
                    newFrom = ""
                    newTo = ""
                } label: {
                    Label("Add word", systemImage: "plus")
                }
                .buttonStyle(VoxaPrimaryButtonStyle(compact: true))
            }

            if store.dict.isEmpty {
                emptyState("No words yet.")
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach($store.dict) { $item in
                            HStack(spacing: 6) {
                                TextField("Heard as", text: $item.from)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .voxaField()
                                TextField("Write as", text: $item.to)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .voxaField()
                                Button {
                                    store.dict.removeAll { $0.id == item.id }
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(VoxaTintedButtonStyle(tint: .voxaDanger, compact: true, iconOnly: true))
                            }
                            .padding(8)
                            .voxaCard(cornerRadius: 15)
                        }
                    }
                    .padding(.bottom, 4)
                }
                .scrollIndicators(.never)
            }
        }
    }
}

// MARK: - Snippets

struct SnippetsPage: View {
    @EnvironmentObject var store: DictationStore
    @State private var trigger = ""
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VoxaSectionLabel(text: "Say the trigger, get the full text")

            HStack(spacing: 6) {
                TextField("Trigger (e.g. my calendar link)", text: $trigger)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .voxaField()
                TextField("Expands to…", text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .voxaField()
                Button {
                    let tr = trigger.trimmingCharacters(in: .whitespaces)
                    guard !tr.isEmpty, !text.isEmpty else { return }
                    store.snips.insert(SnippetItem(trigger: tr, text: text), at: 0)
                    trigger = ""
                    text = ""
                } label: {
                    Label("Add snippet", systemImage: "plus")
                }
                .buttonStyle(VoxaPrimaryButtonStyle(compact: true))
            }

            if store.snips.isEmpty {
                emptyState("No snippets yet.")
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach($store.snips) { $item in
                            HStack(spacing: 6) {
                                TextField("Trigger", text: $item.trigger)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .voxaField()
                                TextField("Expands to", text: $item.text)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .voxaField()
                                Button {
                                    store.snips.removeAll { $0.id == item.id }
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(VoxaTintedButtonStyle(tint: .voxaDanger, compact: true, iconOnly: true))
                            }
                            .padding(8)
                            .voxaCard(cornerRadius: 15)
                        }
                    }
                    .padding(.bottom, 4)
                }
                .scrollIndicators(.never)
            }
        }
    }
}

// MARK: - Settings

struct SettingsPage: View {
    @EnvironmentObject var store: DictationStore

    private let languages: [(String, String)] = [
        ("en", "English"), ("es", "Spanish"), ("fr", "French"), ("de", "German"),
        ("pt", "Portuguese"), ("ko", "Korean"), ("ja", "Japanese"), ("zh", "Chinese"), ("auto", "Auto-detect")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                section("Background") {
                    HStack(spacing: 8) {
                        ForEach(VoxaBackgroundStyle.allCases) { style in
                            let selected = store.cfg.background == style
                            Button {
                                store.cfg.background = style
                            } label: {
                                HStack(spacing: 10) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(style == .pink
                                                  ? AnyShapeStyle(Color.voxaAccentGradient)
                                                  : AnyShapeStyle(Color.white.opacity(0.07)))
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                                    }
                                    .frame(width: 36, height: 36)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(style.name)
                                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.95))
                                        Text(style.detail)
                                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.48))
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 4)
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(Color.voxaPink)
                                    }
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                                .glassEffect(
                                    .regular
                                        .interactive()
                                        .tint(selected ? Color.voxaPink.opacity(0.26) : nil),
                                    in: RoundedRectangle(cornerRadius: 15, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                section("Speech engine") {
                    VStack(alignment: .leading, spacing: 5) {
                        VoxaSegmentedPicker(options: SpeechEngine.allCases, selection: store.cfg.engine, title: { $0.name }) { engine in
                            store.cfg.engine = engine
                        }
                        Text(store.cfg.engine.detail)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.44))
                    }

                    fieldBlock("Groq API key", detail: "Free at console.groq.com → API Keys. Stored only on this Mac.") {
                        SecureField("gsk_…", text: $store.cfg.groqKey)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .voxaField()
                    }

                    fieldBlock("Local Whisper command", detail: "Any command that prints the transcript. {file} is replaced by the 16 kHz WAV recording.") {
                        TextField("", text: $store.cfg.localCmd)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .voxaField()
                    }

                    HStack(spacing: 10) {
                        fieldBlock("Language", detail: "Auto-detect follows what you speak.") {
                            Picker("", selection: $store.cfg.lang) {
                                ForEach(languages, id: \.0) { lang in
                                    Text(lang.1).tag(lang.0)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(maxWidth: 200, alignment: .leading)
                        }
                        Spacer()
                    }
                }

                section("Talk key") {
                    fieldBlock(
                        store.capturingKeys ? "Press your keys now…" : "Keys: \(store.keyLabel)",
                        detail: "Click the button, then hold the key or combo you want to talk with (for example Control + Option) and let go. Hold to talk, release to paste. Tap twice to lock hands-free. ⌘⇧Space toggles dictation anytime."
                    ) {
                        HStack(spacing: 8) {
                            Button(store.capturingKeys ? "Press keys…" : "Change talk key") {
                                store.capturingKeys.toggle()
                            }
                            .buttonStyle(VoxaTintedButtonStyle(tint: .voxaPink))
                            if store.capturingKeys {
                                Button("Cancel") { store.capturingKeys = false }
                                    .buttonStyle(VoxaTintedButtonStyle(compact: true))
                                KeyCaptureField(
                                    onCommit: { codes in
                                        guard !codes.isEmpty else { return }
                                        store.cfg.holdKeys = codes
                                        store.keyMonitor.setBindings(codes)
                                        store.capturingKeys = false
                                    },
                                    onCancel: { store.capturingKeys = false }
                                )
                                .frame(width: 1, height: 1)
                                .opacity(0.01)
                            }
                        }
                    }
                }

                section("Startup") {
                    VoxaToggleRow(
                        title: "Launch at login",
                        detail: "Start Voxa quietly in the menu bar when you log in.",
                        isOn: Binding(
                            get: { store.launchAtLogin },
                            set: { store.setLaunchAtLogin($0) }
                        )
                    )
                    if store.launchAtLoginNeedsApproval {
                        HStack(spacing: 8) {
                            Text("Voxa needs approval in Login Items to start automatically.")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.50))
                            Spacer(minLength: 6)
                            Button {
                                store.openLoginItemsSettings()
                            } label: {
                                Label("Open Login Items", systemImage: "gearshape")
                            }
                            .buttonStyle(VoxaTintedButtonStyle(tint: .voxaPink, compact: true))
                        }
                    }
                }

                section("Behaviour") {
                    VoxaToggleRow(title: "Hands-free", detail: "Double-tap the talk key to lock recording on, tap once to stop.", isOn: $store.cfg.hands)
                    VoxaToggleRow(title: "Paste into the active app", detail: "Send the finished text to wherever your cursor is.", isOn: $store.cfg.autoPaste)
                    VoxaToggleRow(title: "AI clean-up", detail: "Polish grammar, punctuation and style with Groq.", isOn: $store.cfg.aiClean)
                }

                section("Permissions") {
                    HStack(spacing: 8) {
                        statusChip(store.accessibilityReady ? "Accessibility ready" : "Accessibility needed", good: store.accessibilityReady)
                        statusChip(store.listenerReady ? "Key listener ready" : (store.listenTrusted ? "Starting key listener" : "Input Monitoring needed"), good: store.listenerReady)
                        statusChip(store.micAuthorized ? "Microphone ready" : "Microphone needed", good: store.micAuthorized)
                        Spacer()
                    }
                    HStack(spacing: 6) {
                        Button {
                            store.requestAccessibility()
                        } label: {
                            Label("Open Accessibility", systemImage: "hand.raised")
                        }
                        .buttonStyle(VoxaTintedButtonStyle(tint: .voxaPink, compact: true))
                        if store.accessibilityReady && !store.listenerReady {
                            Button {
                                store.requestInputMonitoring()
                            } label: {
                                Label("Open Input Monitoring", systemImage: "keyboard")
                            }
                            .buttonStyle(VoxaTintedButtonStyle(tint: .voxaPink, compact: true))
                        }
                        Button {
                            store.requestMicrophone()
                        } label: {
                            Label("Allow Microphone", systemImage: "mic")
                        }
                        .buttonStyle(VoxaTintedButtonStyle(compact: true))
                        Button {
                            store.refreshPermissions()
                        } label: {
                            Label("Recheck", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(VoxaTintedButtonStyle(compact: true))
                    }
                    HStack(spacing: 6) {
                        Button {
                            NSWorkspace.shared.open(store.dataDir)
                        } label: {
                            Label("Voxa folder", systemImage: "folder")
                        }
                        .buttonStyle(VoxaTintedButtonStyle(compact: true))
                        Button {
                            store.testPaste()
                        } label: {
                            Label("Test paste in 3s", systemImage: "doc.on.clipboard")
                        }
                        .buttonStyle(VoxaTintedButtonStyle(compact: true))
                    }
                    Text(store.dataFolderPath)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.32))
                        .textSelection(.enabled)
                }
            }
            .padding(.bottom, 6)
        }
        .scrollIndicators(.never)
        .onAppear {
            store.refreshPermissions()
            store.refreshLaunchAtLogin()
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VoxaSectionLabel(text: title)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .voxaCard(cornerRadius: 18)
    }

    private func statusChip(_ text: String, good: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(good ? Color.voxaMint : Color.voxaAmber)
                .frame(width: 5, height: 5)
            Text(text)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .glassEffect(.regular, in: Capsule())
    }
}

// MARK: - Key capture

struct KeyCaptureField: NSViewRepresentable {
    let onCommit: ([Int]) -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> KeyCaptureNSView {
        let view = KeyCaptureNSView()
        view.onCommit = onCommit
        view.onCancel = onCancel
        return view
    }

    func updateNSView(_ nsView: KeyCaptureNSView, context: Context) {
        nsView.onCommit = onCommit
        nsView.onCancel = onCancel
        DispatchQueue.main.async {
            nsView.window?.makeFirstResponder(nsView)
        }
    }
}

final class KeyCaptureNSView: NSView {
    var onCommit: ([Int]) -> Void = { _ in }
    var onCancel: () -> Void = {}
    private var ordered: [Int] = []

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onCancel()
            return
        }
        let code = Int(event.keyCode)
        if !ordered.contains(code) { ordered.append(code) }
        if !KeyNames.isModifier(code) {
            onCommit(ordered)
            ordered.removeAll()
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Capture Command-based combos instead of letting the menu swallow them.
        if event.type == .keyDown {
            keyDown(with: event)
            return true
        }
        return false
    }

    override func keyUp(with event: NSEvent) {
        let code = Int(event.keyCode)
        ordered.removeAll { $0 == code }
        if ordered.isEmpty && !event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command)
            && !event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.control)
            && !event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.option)
            && !event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.shift) {
            // no-op: wait for next capture attempt
        }
    }

    override func flagsChanged(with event: NSEvent) {
        let code = Int(event.keyCode)
        let active: Bool
        switch code {
        case 54, 55: active = event.modifierFlags.contains(.command)
        case 56, 57: active = event.modifierFlags.contains(.shift)
        case 58, 61: active = event.modifierFlags.contains(.option)
        case 59, 62: active = event.modifierFlags.contains(.control)
        case 63: active = event.modifierFlags.contains(.function)
        default: active = false
        }
        if active {
            if !ordered.contains(code) { ordered.append(code) }
        } else {
            let snapshot = ordered
            let allModifiers = !snapshot.isEmpty && snapshot.allSatisfy { KeyNames.isModifier($0) }
            ordered.removeAll { $0 == code }
            if allModifiers && ordered.isEmpty {
                onCommit(snapshot)
                ordered.removeAll()
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
    }
}
