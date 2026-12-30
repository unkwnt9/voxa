import AppKit
import ApplicationServices
import Foundation

/// Global push-to-talk listener built on a CGEvent tap, replacing the external helper.
final class KeyMonitor {
    var onDown: (() -> Void)?
    var onUp: (() -> Void)?

    private var bindings: Set<Int> = []
    private var pressed = Set<Int>()
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var retryTimer: Timer?
    private var wasActive = false
    private var askedListenAccess = false
    private var askedAccessibility = false

    var isReady: Bool { tap != nil }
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
        pressed.removeAll()
        wasActive = false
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

    private func ensureTap() {
        guard AXIsProcessTrusted() else { return }
        guard tap == nil else { return }
        let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)
        let cb: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<KeyMonitor>.fromOpaque(refcon).takeUnretainedValue()
            return monitor.handle(type: type, event: event)
        }
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        if let t = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                     options: .defaultTap, eventsOfInterest: mask,
                                     callback: cb, userInfo: userInfo) {
            tap = t
            let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
            runLoopSource = src
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
            CGEvent.tapEnable(tap: t, enable: true)
        } else if !askedListenAccess {
            askedListenAccess = true
            CGRequestListenEventAccess()
        }
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        let code = Int(event.getIntegerValueField(.keyboardEventKeycode))
        guard bindings.contains(code) else { return Unmanaged.passUnretained(event) }
        let isMod = KeyNames.isModifier(code)
        switch type {
        case .keyDown:
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
                return isMod ? Unmanaged.passUnretained(event) : nil
            }
            pressed.insert(code)
            emitIfChanged()
            return isMod ? Unmanaged.passUnretained(event) : nil
        case .keyUp:
            pressed.remove(code)
            emitIfChanged()
            return isMod ? Unmanaged.passUnretained(event) : nil
        case .flagsChanged:
            if pressed.contains(code) { pressed.remove(code) } else { pressed.insert(code) }
            emitIfChanged()
            return Unmanaged.passUnretained(event)
        default:
            return Unmanaged.passUnretained(event)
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
