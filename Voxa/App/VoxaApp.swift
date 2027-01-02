import AppKit
import CoreText
import SwiftUI

@main
struct VoxaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: DictationStore?
    private var windowController: MainWindowController?
    private var statusController: StatusItemController?
    private var overlayController: OverlayPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }

        registerBundledFonts()
        installMainMenu()
        terminateOtherInstances()

        let store = DictationStore()
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "--page"), i + 1 < args.count, let page = VoxaPage(rawValue: args[i + 1]) {
            store.page = page
        }
        let window = MainWindowController(store: store)
        let status = StatusItemController(store: store)
        let overlay = OverlayPanelController(store: store)
        status.openWindow = { [weak self] in self?.showMainWindow() }
        window.onClose = { [weak self] in
            self?.statusController?.refresh()
        }

        self.store = store
        self.windowController = window
        self.statusController = status
        self.overlayController = overlay

        store.keyMonitor.setBindings(store.cfg.holdKeys)
        store.keyMonitor.start()

        let launchedAtLogin = Self.wasLaunchedAtLogin()
        if !launchedAtLogin && !ProcessInfo.processInfo.arguments.contains("--background") {
            showMainWindow()
        }
        status.refresh()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    /// True when LaunchServices started us as a login item, where Voxa should
    /// stay quietly in the menu bar instead of opening its window over the desktop.
    private static func wasLaunchedAtLogin() -> Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == kAEOpenApplication,
              let prop = event.paramDescriptor(forKeyword: keyAEPropData) else { return false }
        return prop.enumCodeValue == keyAELaunchedAsLogInItem
    }

    private func showMainWindow() {
        windowController?.show()
        statusController?.refresh()
    }

    /// Ensures a fresh launch replaces an older copy instead of leaving two menu bar icons behind.
    private func terminateOtherInstances() {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let bundleID = Bundle.main.bundleIdentifier
        for app in NSWorkspace.shared.runningApplications {
            guard app.processIdentifier != currentPID,
                  app.bundleIdentifier == bundleID else { continue }
            app.terminate()
        }
    }

    private func registerBundledFonts() {
        guard let url = Bundle.main.url(forResource: "HooeyDEMO-Regular", withExtension: "otf") else { return }
        var error: Unmanaged<CFError>?
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu(title: "Voxa")
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "About Voxa", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide Voxa", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        appMenu.items.last?.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        let quit = appMenu.addItem(withTitle: "Quit Voxa", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command]

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        NSApp.mainMenu = mainMenu
    }
}
