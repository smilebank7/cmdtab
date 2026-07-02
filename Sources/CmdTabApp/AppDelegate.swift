import AppKit
import CmdTabCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let services = AppServiceContainer()
    private var settingsWindowController: NSWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        configureApplicationMenu()
        services.prepareForLaunch()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc private func showSettingsWindow(_ sender: Any?) {
        if let settingsWindowController {
            settingsWindowController.showWindow(sender)
            settingsWindowController.window?.makeKeyAndOrderFront(sender)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hostingController = NSHostingController(rootView: SettingsView(settings: services.settingsStore))
        let window = NSWindow(contentViewController: hostingController)
        window.title = "CmdTab Settings"
        window.setContentSize(NSSize(width: 420, height: 260))
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        window.delegate = self

        let controller = NSWindowController(window: window)
        settingsWindowController = controller
        controller.showWindow(sender)
        window.makeKeyAndOrderFront(sender)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showSwitcher(_ sender: Any?) {
        services.showSwitcher()
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              window === settingsWindowController?.window else {
            return
        }

        settingsWindowController = nil
    }

    private func configureApplicationMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()

        appMenu.addItem(
            withTitle: "Settings…",
            action: #selector(showSettingsWindow(_:)),
            keyEquivalent: ","
        )
        appMenu.addItem(
            withTitle: "Show Switcher",
            action: #selector(showSwitcher(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(
            withTitle: "Quit CmdTab",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)
        NSApp.mainMenu = mainMenu
    }
}

@MainActor
private final class AppServiceContainer {
    let settingsStore: SettingsStore
    private let overlayController: SwitcherOverlayController
    private let hotKeyService = CarbonHotKeyService()
    private var hotKeyTask: Task<Void, Never>?

    init(environment: [String: String] = ProcessInfo.processInfo.environment) {
        let loadedSettings = SettingsStore.fromEnvironment(environment)
        self.settingsStore = loadedSettings
        self.overlayController = SwitcherOverlayController(settings: loadedSettings)
    }

    func prepareForLaunch() {
        _ = ReleaseDiagnostics(
            appVersion: "0.1.0",
            buildNumber: "0",
            macOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            settings: settingsStore
        )
        _ = IPCompliance.cleanRoomAuthored(by: "CmdTab app shell", notes: "Launch skeleton")
        do {
            try hotKeyService.startObserving(settingsStore.activationChord)
        } catch {
            presentHotKeyFailure(error)
            return
        }
        hotKeyTask = Task { [hotKeyService, overlayController, weak self] in
            while !Task.isCancelled {
                do {
                    _ = try await hotKeyService.nextEvent()
                    overlayController.toggle()
                } catch {
                    self?.presentHotKeyFailure(error)
                    break
                }
            }
        }
    }

    deinit {
        hotKeyTask?.cancel()
        hotKeyService.stopObserving()
    }

    func showSwitcher() {
        overlayController.toggle()
    }

    private func presentHotKeyFailure(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = "CmdTab shortcut is unavailable"
        alert.informativeText = "The configured press-to-toggle shortcut could not be registered. Use the Show Switcher menu item and free the configured shortcut before trying again. Error: \(error)"
        alert.alertStyle = .warning
        alert.runModal()
    }
}
