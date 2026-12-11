import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var loginItem: NSMenuItem!
    /// The screen whose menu bar was clicked to open the menu.
    private var targetScreen: NSScreen?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.split.2x2",
                                           accessibilityDescription: "TileHere")

        let menu = NSMenu()
        menu.delegate = self

        let layout = NSMenuItem(title: "Auto Layout", action: #selector(autoLayout), keyEquivalent: "")
        layout.target = self
        menu.addItem(layout)

        menu.addItem(.separator())

        loginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit TileHere", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu

        // Ask for Accessibility permission up front (needed to move other apps' windows).
        _ = Tiler.isTrusted(prompt: true)
    }

    func menuWillOpen(_ menu: NSMenu) {
        // The mouse is on the menu bar that was just clicked: that's the screen to tile.
        targetScreen = Tiler.screenUnderMouse()
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func autoLayout() {
        guard Tiler.isTrusted(prompt: true) else { return }
        guard let screen = targetScreen ?? Tiler.screenUnderMouse() else { return }
        Tiler.tile(screen: screen)
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change Launch at Login"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
