import AppKit
import Combine
import CoreGraphics
import Foundation
import ServiceManagement

@MainActor
final class DictationStore: ObservableObject {
    @Published var cfg = VoxaConfig() { didSet { if !loading { save() } } }
    @Published var history: [HistoryEntry] = [] { didSet { if !loading { save() } } }
    @Published var dict: [DictionaryItem] = [] { didSet { if !loading { save() } } }
    @Published var snips: [SnippetItem] = [] { didSet { if !loading { save() } } }
    @Published var use: [UsageSample] = [] { didSet { if !loading { save() } } }

    @Published var phase: Phase = .idle
    @Published var stateText: String = "Ready to listen"
    @Published var liveText: String = "Hold your talk key, speak, let go. Clean text lands wherever your cursor is."
    @Published var levels: [CGFloat] = DictationStore.idleLevels
    @Published var toast: String?
    @Published var page: VoxaPage = .home
    @Published var accessibilityReady = false
    @Published var listenTrusted = false
    @Published var listenerReady = false
    @Published var micAuthorized = false
    @Published var historyQuery = ""
    @Published var capturingKeys = false
    @Published var launchAtLogin = false
    @Published var launchAtLoginNeedsApproval = false

    let recorder = AudioRecorder()
    let keyMonitor = KeyMonitor()

    private var loading = true
    private var permissionTimer: Timer?
    private var toastTask: Task<Void, Never>?
    private var locked = false
    private var downAt: Date?
    private var lastTap: Date = .distantPast

    static var idleLevels: [CGFloat] {
        (0..<26).map { 0.10 + 0.18 * abs(sin(Double($0) * 0.72)) }
    }

    let dataDir: URL
    private let dataFile: URL

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Voxa", isDirectory: true)
        dataDir = support ?? FileManager.default.temporaryDirectory.appendingPathComponent("Voxa")
        dataFile = dataDir.appendingPathComponent("voxa-data.json")
        try? FileManager.default.createDirectory(at: dataDir, withIntermediateDirectories: true)
        load()
        loading = false

        recorder.onLevel = { [weak self] level in
            Task { @MainActor [weak self] in
                guard let self else { return }
                var v = self.levels
                v.removeFirst()
                v.append(max(0.08, min(1, level)))
                self.levels = v
            }
        }
        keyMonitor.onDown = { [weak self] in self?.keyDown() }
        keyMonitor.onUp = { [weak self] in self?.keyUp() }
        keyMonitor.onHotkey = { [weak self] in self?.toggleByButton() }
        refreshPermissions()
        refreshLaunchAtLogin()
        let timer = Timer(timeInterval: 0.7, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshPermissions() }
        }
        RunLoop.main.add(timer, forMode: .common)
        permissionTimer = timer
    }

    // MARK: - Persistence

    private func load() {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: dataFile),
              let file = try? dec.decode(VoxaDataFile.self, from: data) else { return }
        cfg = file.cfg
        history = file.hist
        dict = file.dict
        snips = file.snips
        use = file.use
    }

    private func save() {
        let file = VoxaDataFile(cfg: cfg, hist: history, dict: dict, snips: snips, use: use)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        if let data = try? enc.encode(file) { try? data.write(to: dataFile, options: .atomic) }
    }

    // MARK: - Permissions / status

    func refreshPermissions() {
        let ax = keyMonitor.isTrusted
        let listen = keyMonitor.isListenTrusted
        let ready = keyMonitor.isReady
        let mic = AudioRecorder.authorizationStatus() == .authorized
        if accessibilityReady != ax { accessibilityReady = ax }
        if listenTrusted != listen { listenTrusted = listen }
        if listenerReady != ready { listenerReady = ready }
        if micAuthorized != mic { micAuthorized = mic }
    }

    var permissionOK: Bool { accessibilityReady && listenerReady }

    func requestAccessibility() {
        KeyMonitor.promptAccessibility()
        KeyMonitor.openAccessibilitySettings()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.refreshPermissions()
            self?.keyMonitor.start()
            self?.keyMonitor.setBindings(self?.cfg.holdKeys ?? [])
        }
    }

    func requestInputMonitoring() {
        _ = CGRequestListenEventAccess()
        KeyMonitor.openInputMonitoringSettings()
        keyMonitor.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.refreshPermissions()
        }
    }

    func requestMissingPermission() {
        if !accessibilityReady {
            requestAccessibility()
        } else if !listenerReady {
            requestInputMonitoring()
        }
    }

    func requestMicrophone() {
        Task {
            let ok = await AudioRecorder.requestAccess()
            micAuthorized = ok
            if !ok { showToast("Microphone access was declined. Enable it in System Settings.") }
        }
    }

    var engineOK: Bool {
        switch cfg.engine {
        case .groq: return cfg.groqKey.range(of: "^[A-Za-z0-9_\\-]{20,}$", options: .regularExpression) != nil
        case .local: return !cfg.localCmd.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    var statusLabel: String {
        if !accessibilityReady { return "Allow Accessibility to listen for your talk key" }
        if !listenerReady {
            return listenTrusted ? "Starting key listener…" : "Allow Input Monitoring to listen for your talk key"
        }
        switch cfg.engine {
        case .groq: return engineOK ? "Groq Whisper ready" : "Add a Groq key in Settings"
        case .local: return engineOK ? "Local Whisper ready" : "Set a local command"
        }
    }

    var keyLabel: String {
        cfg.holdKeys.map(KeyNames.name).joined(separator: " + ")
    }

    var subtitle: String {
        switch phase {
        case .recording: return locked ? "Listening hands-free" : "Listening"
        case .busy: return "Working"
        case .idle:
            if !accessibilityReady { return "Waiting for Accessibility permission" }
            if !listenerReady { return listenTrusted ? "Starting key listener" : "Waiting for Input Monitoring permission" }
            return StatusCopy.subtitle(history: history)
        }
    }

    // MARK: - Launch at login

    func refreshLaunchAtLogin() {
        let status = SMAppService.mainApp.status
        let on = status == .enabled || status == .requiresApproval
        if launchAtLogin != on { launchAtLogin = on }
        let approval = status == .requiresApproval
        if launchAtLoginNeedsApproval != approval { launchAtLoginNeedsApproval = approval }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status == .notRegistered {
                    try SMAppService.mainApp.register()
                } else if SMAppService.mainApp.status == .notFound {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status != .notRegistered {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            showToast("Couldn't update Launch at Login: \(error.localizedDescription)")
        }
        refreshLaunchAtLogin()
        if launchAtLoginNeedsApproval {
            showToast("Allow Voxa in System Settings → General → Login Items.")
        }
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    // MARK: - Key handling

    func keyDown() {
        refreshPermissions()
        if phase == .busy { return }
        if phase == .recording && locked {
            locked = false
            finishRecording()
            return
        }
        guard phase == .idle else { return }
        downAt = Date()
        beginRecording()
    }

    func keyUp() {
        guard phase == .recording, !locked else { return }
        let now = Date()
        let held = now.timeIntervalSince(downAt ?? now)
        if cfg.hands && held < 0.3 && now.timeIntervalSince(lastTap) < 0.7 {
            locked = true
            lastTap = .distantPast
            stateText = "Listening (hands-free)…"
            return
        }
        if held < 0.3 { lastTap = now }
        finishRecording()
    }

    func toggleByButton() {
        switch phase {
        case .idle: beginRecording()
        case .recording:
            locked = false
            finishRecording()
        case .busy: break
        }
    }

    // MARK: - Recording flow

    private func beginRecording() {
        guard engineOK else {
            page = .settings
            showToast(cfg.engine == .groq ? "Add your Groq key to start dictating." : "Set a local Whisper command first.")
            return
        }
        if AudioRecorder.authorizationStatus() == .notDetermined {
            requestMicrophone()
        }
        do {
            try recorder.start()
        } catch {
            showToast("Microphone unavailable: \(error.localizedDescription)")
            return
        }
        locked = false
        phase = .recording
        stateText = "Listening…"
        liveText = "Keep holding while you talk. Let go to paste."
        levels = DictationStore.idleLevels
    }

    private func finishRecording() {
        guard let result = recorder.stop() else {
            phase = .idle
            stateText = "Ready to listen"
            return
        }
        if result.secs < 0.4 {
            phase = .idle
            stateText = "Ready to listen"
            levels = DictationStore.idleLevels
            showToast("Too short — hold on a moment longer.")
            return
        }
        phase = .busy
        stateText = "Transcribing…"
        let url = result.url
        let secs = result.secs
        Task { await process(url: url, secs: secs) }
    }

    private func process(url: URL, secs: Double) async {
        do {
            let raw = try await transcribe(url: url)
            if raw.isEmpty {
                phase = .idle
                stateText = "Ready to listen"
                showToast("Heard nothing. Check your microphone.")
                return
            }
            try await finish(raw: raw, secs: secs)
        } catch {
            phase = .idle
            stateText = "Ready to listen"
            showToast("Something went wrong: \(error.localizedDescription)")
        }
    }

    private func transcribe(url: URL) async throws -> String {
        switch cfg.engine {
        case .groq:
            let wakeHint = "Hey \(cfg.wake)"
            let terms = ([wakeHint] + dict.map { $0.to }).joined(separator: ", ")
                .replacingOccurrences(of: "[^A-Za-z0-9 ,.\\-]", with: "", options: .regularExpression)
            let hint = terms
            let lang = cfg.lang == "auto" ? "" : cfg.lang
            return try await GroqClient.transcribe(key: cfg.groqKey, file: url, mime: "audio/wav", lang: lang, prompt: String(hint.prefix(400)))
        case .local:
            let file = url.path.replacingOccurrences(of: "'", with: "'\\''")
            let cmd = cfg.localCmd.replacingOccurrences(of: "{file}", with: file)
            let out = try await runShell(cmd)
            return out
                .replacingOccurrences(of: "\\[[\\d:.\\s\\->]+\\]", with: "", options: .regularExpression)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private func runShell(_ command: String) async throws -> String {
        try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/bin/zsh")
                p.arguments = ["-lc", command]
                let pipe = Pipe()
                p.standardOutput = pipe
                p.standardError = pipe
                do {
                    try p.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    p.waitUntilExit()
                    let text = String(data: data, encoding: .utf8) ?? ""
                    if p.terminationStatus != 0 && text.isEmpty {
                        cont.resume(throwing: NSError(domain: "Voxa", code: Int(p.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "Local command failed"]))
                    } else {
                        cont.resume(returning: text)
                    }
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    private func finish(raw: String, secs: Double) async throws {
        var out: String
        var enter = false
        if let instruction = TextProcessing.stripWake(raw, wake: cfg.wake) {
            stateText = "Thinking…"
            guard cfg.engine == .groq, engineOK else {
                phase = .idle
                stateText = "Ready to listen"
                showToast("Command Mode needs the Groq engine and a Groq key.")
                return
            }
            let selection = PasteHelper.copySelection()
            let prompt = TextProcessing.commandPrompt(instruction: instruction, selection: selection.isEmpty ? nil : selection)
            let result: String
            do {
                result = try await GroqClient.chat(key: cfg.groqKey, prompt: prompt, maxTokens: 1400)
            } catch {
                phase = .idle
                stateText = "Ready to listen"
                showToast("Command Mode failed: \(error.localizedDescription)")
                return
            }
            out = result
        } else {
            let vc = TextProcessing.voiceCommands(raw)
            enter = vc.enter
            var s = TextProcessing.applySnips(TextProcessing.applyDict(vc.text, dict), snips)
            var trail = ""
            if let re = try? NSRegularExpression(pattern: "(\\[\\[N[PL]\\]\\]\\s*)+$") {
                let range = NSRange(s.startIndex..., in: s)
                if let m = re.firstMatch(in: s, range: range), let r = Range(m.range, in: s) {
                    trail = s[r].contains("NP") ? "\n\n" : "\n"
                    s.removeSubrange(r)
                }
            }
            let mode = cfg.mode
            if mode == .raw || !cfg.aiClean || (mode == .clean && TextProcessing.words(s) < 7 && !TextProcessing.needsAI(s)) {
                out = mode == .raw ? s : TextProcessing.basic(s)
            } else {
                stateText = "Polishing…"
                let prompt = TextProcessing.cleanupPrompt(mode: mode, custom: cfg.custom, dict: dict, text: s)
                let big = mode == .email || mode == .custom
                if let result = await ai(prompt, maxTokens: big ? 1400 : 800) {
                    out = TextProcessing.applyDict(result, dict)
                } else {
                    out = TextProcessing.basic(s)
                }
            }
            out = TextProcessing.fixTokens(out) + trail
        }

        let entry = HistoryEntry(id: UUID(), t: Date(), raw: raw, out: out, words: TextProcessing.words(out), rawWords: TextProcessing.words(raw), secs: secs, mode: cfg.mode)
        history.insert(entry, at: 0)
        if history.count > 500 { history = Array(history.prefix(500)) }
        if cfg.engine == .groq {
            use.append(UsageSample(t: entry.t, secs: secs))
        }
        save()

        if cfg.autoPaste {
            stateText = "Pasting…"
            PasteHelper.paste(out, enter: enter)
        }
        phase = .idle
        stateText = "Ready to listen"
        liveText = out
        levels = DictationStore.idleLevels
    }

    private func ai(_ prompt: String, maxTokens: Int) async -> String? {
        guard cfg.engine == .groq, engineOK else { return nil }
        do {
            return try await GroqClient.chat(key: cfg.groqKey, prompt: prompt, maxTokens: maxTokens)
        } catch {
            return nil
        }
    }

    // MARK: - Stats

    var wordsThisWeek: Int {
        let start = weekStart()
        return history.filter { $0.t >= start }.reduce(0) { $0 + $1.words }
    }

    var wordsToday: Int {
        let start = Calendar.current.startOfDay(for: Date())
        return history.filter { $0.t >= start }.reduce(0) { $0 + $1.words }
    }

    var avgWPM: Int {
        let totalSecs = history.reduce(0.0) { $0 + $1.secs }
        guard totalSecs > 3 else { return 0 }
        let raw = history.reduce(0) { $0 + $1.rawWords }
        return Int((Double(raw) / (totalSecs / 60)).rounded())
    }

    var minutesSaved: Double {
        max(0, history.reduce(0.0) { $0 + Double($1.words) / 40.0 - $1.secs / 60.0 })
    }

    var usageHour: Double {
        let cutoff = Date().addingTimeInterval(-3600)
        return use.filter { $0.t > cutoff }.reduce(0) { $0 + $1.secs }
    }

    var usageDay: Double {
        let cutoff = Date().addingTimeInterval(-86400)
        return use.filter { $0.t > cutoff }.reduce(0) { $0 + $1.secs }
    }

    private func weekStart() -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        comps.weekday = 2
        return cal.date(from: comps) ?? cal.startOfDay(for: Date())
    }

    var filteredHistory: [HistoryEntry] {
        let q = historyQuery.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return history }
        return history.filter { $0.out.lowercased().contains(q) || $0.raw.lowercased().contains(q) }
    }

    func deleteHistory(_ entry: HistoryEntry) {
        history.removeAll { $0.id == entry.id }
    }

    // MARK: - UI helpers

    func showToast(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3.6))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    func testPaste() {
        showToast("Click into another app — pasting in 3 seconds…")
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            PasteHelper.paste("Hello from Voxa 👋", enter: false)
        }
    }

    var dataFolderPath: String { dataDir.path }
}

enum StatusCopy {
    static func subtitle(history: [HistoryEntry]) -> String {
        let today = Calendar.current.startOfDay(for: Date())
        let count = history.filter { $0.t >= today }.count
        if count > 0 { return "\(count) dictation\(count == 1 ? "" : "s") today" }
        return "Hold your talk key to dictate"
    }
}
