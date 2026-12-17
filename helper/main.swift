import Cocoa
import ApplicationServices

// Voxa macOS helper: global hold-to-talk key listener + paste/copy/enter via CGEvent.

func out(_ s: String) {
    print(s)
    fflush(stdout)
}

func postKey(_ code: CGKeyCode, flags: CGEventFlags = []) {
    let src = CGEventSource(stateID: .hidSystemState)
    let kd = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true)
    kd?.flags = flags
    kd?.post(tap: .cghidEventTap)
    usleep(15000)
    let ku = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false)
    ku?.flags = flags
    ku?.post(tap: .cghidEventTap)
}

func setClipboard(_ s: String) {
    let pb = NSPasteboard.general
    pb.clearContents()
    pb.setString(s, forType: .string)
}

func pasteFile(_ path: String) {
    do {
        let text = try String(contentsOfFile: path, encoding: .utf8)
        setClipboard(text)
    } catch {
        out("pasteerr \(error.localizedDescription)")
        return
    }
    usleep(60000)
    postKey(9, flags: .maskCommand) // Cmd+V
    out("pasted")
}

let args = CommandLine.arguments

// One-shot modes used for selection grab / fallback paste.
if let i = args.firstIndex(of: "--paste"), i + 1 < args.count {
    pasteFile(args[i + 1])
    exit(0)
}
if args.contains("--copy") {
    postKey(8, flags: .maskCommand) // Cmd+C
    usleep(220000)
    out(NSPasteboard.general.string(forType: .string) ?? "")
    exit(0)
}
if args.contains("--enter") {
    postKey(36)
    exit(0)
}

// Persistent key-listener mode.
var bindings = Set<Int64>()
if let i = args.firstIndex(of: "--keys"), i + 1 < args.count {
    for part in args[i + 1].split(separator: ",") {
        if let v = Int64(part.trimmingCharacters(in: .whitespaces)) { bindings.insert(v) }
    }
}
let modifierCodes: Set<Int64> = [54, 55, 56, 57, 58, 59, 60, 61, 62]
var pressed = Set<Int64>()
var active = false
var tap: CFMachPort?
var ready = false

func emitIfChanged() {
    let now = !bindings.isEmpty && bindings.allSatisfy { pressed.contains($0) }
    if now && !active { out("DOWN") }
    if !now && active { out("UP") }
    active = now
}

func createTap() -> Bool {
    let mask: CGEventMask = (1 << CGEventType.keyDown.rawValue) |
                            (1 << CGEventType.keyUp.rawValue) |
                            (1 << CGEventType.flagsChanged.rawValue)
    let cb: CGEventTapCallBack = { _, type, event, _ in
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let t = tap { CGEvent.tapEnable(tap: t, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        guard bindings.contains(code) else { return Unmanaged.passUnretained(event) }
        let isMod = modifierCodes.contains(code)
        switch type {
        case .keyDown:
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
                // Swallow repeats of a bound non-modifier key so it does not type.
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
    tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                            options: .defaultTap, eventsOfInterest: mask,
                            callback: cb, userInfo: nil)
    if let t = tap {
        let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, t, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), src, .commonModes)
        CGEvent.tapEnable(tap: t, enable: true)
        return true
    }
    return false
}

func ensureTap() {
    if ready { return }
    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    let trusted = AXIsProcessTrustedWithOptions(opts)
    if !trusted {
        return
    }
    if tap == nil && !createTap() { return }
    ready = true
    out("ready")
}

ensureTap()
if !ready { out("warn allow Voxa in System Settings > Privacy & Security > Accessibility") }

let timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
    if !ready { ensureTap() }
}
RunLoop.current.add(timer, forMode: RunLoop.Mode.common)

// stdin commands: P:<file> paste file, K:enter press return.
DispatchQueue.global(qos: .userInitiated).async {
    while let line = readLine() {
        let l = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if l == "K:enter" {
            postKey(36)
            out("entered")
        } else if l.hasPrefix("P:") {
            pasteFile(String(l.dropFirst(2)))
        }
    }
    exit(0)
}

CFRunLoopRun()
