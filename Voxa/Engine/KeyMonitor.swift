import AppKit
import ApplicationServices
import Foundation

/// Global push-to-talk listener built on a CGEvent tap, replacing the external helper.
/// Falls back to NSEvent global monitors when a tap cannot be created, and also handles
/// the Command + Shift + Space toggle hotkey from the original app.
final class KeyMonitor {
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?
    var onHotkey: (() -> Void)?

    private var bindings: Set<Int> = []
    private var pressed = Set<Int>()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var retryTimer: Timer?
    private var eventMonitors: [Any] = []
    private var wasActive = false
    private var hotkeyDown = false
    private var askedListenAccess = false
    private var askedAccessibility = false

    var isReady: Bool { tap != nil || !eventMonitors.isEmpty }
    var isTrusted: Bool { AXIsProcessTrusted() }
    var isListenTrusted: Bool { CGPreflightListenEventAccess() }

    static func promptAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    static func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func setBindings(_ codes: [Int]) {
        bindings = Set(codes)
        resetState()
        ensureTap()
    }

    func start() {
        ensureTap()
        if !isTrusted && !askedAccessibility {
            askedAccessibility = true
            Self.promptAccessibility()
        }
        let timer = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in
            self?.ensureTap()
        }
        RunLoop.main.add(timer, forMode: .common)
        retryTimer = timer
    }

    private func resetState() {
        pressed.removeAll()
        wasActive = false
        hotkeyDown = false
    }

    private func ensureTap() {
        guard AXIsProcessTrusted() else { return }
        if let tap {
            if !CGEvent.tapIsEnabled(tap: tap) {
                CGEvent.tapEnable(tap: tap, enable: true)
                resetState()
            }
            removeEventMonitors()
            return
        }
        if createTap() {
            removeEventMonitors()
            return
        }
        // A listen-only NSEvent monitor only needs Accessibility on most macOS builds,
        // so keep the talk key alive even when Input Monitoring has not been granted.
        installEventMonitors()
        if !askedListenAccess && !isReady {
            askedListenAccess = true
            _ = CGRequestListenEventAccess()
        }
    }

    private func createTap() -> Bool {
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)
        let cb: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<KeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
            return monitor.handleTap(type: type, event: event)
        }
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                        options: .defaultTap, eventsOfInterest: mask,
                                        callback: cb, userInfo: userInfo) else {
            return false
        }
        tap = t
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }

    private func installEventMonitors() {
        guard eventMonitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.keyDown, .keyUp, .flagsChanged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] event in
            self?.handleNSEvent(event)
        }) {
            eventMonitors.append(m)
        }
    }

    private func removeEventMonitors() {
        guard !eventMonitors.isEmpty else { return }
        eventMonitors.forEach { NSEvent.removeMonitor($0) }
        eventMonitors.removeAll()
        resetState()
    }

    private func handleTap(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            resetState()
            return Unmanaged.passUnretained(event)
        }
        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        let repeatKey = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
        let flags = event.flags
        let kind: KeyKind
        switch type {
        case .keyDown: kind = .down
        case .keyUp: kind = .up
        case .flagsChanged: kind = .flags
        default: return Unmanaged.passUnretained(event)
        }
        let swallow = process(kind: kind, code: code, isRepeat: repeatKey,
                              command: flags.contains(.maskCommand),
                              shift: flags.contains(.maskShift))
        return swallow ? nil : Unmanaged.passUnretained(event)
    }

    private func handleNSEvent(_ event: NSEvent) {
        let kind: KeyKind
        switch event.type {
        case .keyDown: kind = .down
        case .keyUp: kind = .up
        case .flagsChanged: kind = .flags
        default: return
        }
        let flags = event.modifierFlags
        _ = process(kind: kind, code: Int(event.keyCode), isRepeat: event.isARepeat,
                    command: flags.contains(.command), shift: flags.contains(.shift))
    }

    private enum KeyKind { case down, up, flags }

    /// Returns true when the event should be swallowed so a bound talk key does not type.
    private func process(kind: KeyKind, code: Int, isRepeat: Bool, command: Bool, shift: Bool) -> Bool {
        // Command + Shift + Space toggles dictation, matching the original app's global hotkey.
        if code == 49 && command && shift {
            if kind == .down {
                if !isRepeat {
                    hotkeyDown = true
                    DispatchQueue.main.async { [weak self] in self?.onHotkey?() }
                }
                return true
            }
            if kind == .up {
                let wasDown = hotkeyDown
                hotkeyDown = false
                return wasDown
            }
        }

        // Compatibility for ISO keyboards where the key next to 1 reports 10 instead of 50.
        if code == 10 && bindings.contains(50) && !bindings.contains(10) {
            return process(kind: kind, code: 50, isRepeat: isRepeat, command: command, shift: shift)
        }
        if code == 50 && bindings.contains(10) && !bindings.contains(50) {
            return process(kind: kind, code: 10, isRepeat: isRepeat, command: command, shift: shift)
        }
        guard bindings.contains(code) else { return false }
        let isMod = KeyNames.isModifier(code)
        switch kind {
        case .down:
            if isRepeat { return !isMod }
            pressed.insert(code)
            emitIfChanged()
            return !isMod
        case .up:
            pressed.remove(code)
            emitIfChanged()
            return !isMod
        case .flags:
            if pressed.contains(code) { pressed.remove(code) } else { pressed.insert(code) }
            emitIfChanged()
            return false
        }
    }

    private func emitIfChanged() {
        let now = !bindings.isEmpty && bindings.allSatisfy { pressed.contains($0) }
        if now && !wasActive {
            wasActive = true
            DispatchQueue.main.async { [weak self] in self?.onDown?() }
        }
        if !now && wasActive {
            wasActive = false
            DispatchQueue.main.async { [weak self] in self?.onUp?() }
        }
    }
}
