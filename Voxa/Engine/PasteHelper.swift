import AppKit
import ApplicationServices
import Foundation

enum PasteHelper {
    private static func postKey(_ code: CGKeyCode, flags: CGEventFlags = []) {
        let src = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true)
        down?.flags = flags
        down?.post(tap: .cghidEventTap)
        usleep(15000)
        let up = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false)
        up?.flags = flags
        up?.post(tap: .cghidEventTap)
    }

    static func setClipboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    static func paste(_ text: String, enter: Bool) {
        setClipboard(text)
        usleep(70000)
        postKey(9, flags: .maskCommand) // V
        if enter {
            usleep(90000)
            postKey(36)
        }
    }

    static func pressEnter() {
        postKey(36)
    }

    static func copySelection() -> String {
        let pb = NSPasteboard.general
        let sentinel = "voxa-copy-\(UUID().uuidString)"
        pb.clearContents()
        pb.setString(sentinel, forType: .string)
        postKey(8, flags: .maskCommand) // C
        let deadline = Date().addingTimeInterval(0.65)
        while Date() < deadline {
            usleep(30000)
            if let s = pb.string(forType: .string), s != sentinel {
                return s.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        return ""
    }
}
