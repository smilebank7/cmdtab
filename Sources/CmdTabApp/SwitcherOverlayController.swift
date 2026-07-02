import AppKit
import CmdTabCore
import SwiftUI

@MainActor
final class SwitcherOverlayController: NSObject {
    private let viewModel: SwitcherViewModel
    private var window: NSPanel?
    private var keyMonitor: Any?

    convenience init(settings: SettingsStore = .defaults) {
        self.init(viewModel: SwitcherViewModel(settings: settings))
    }

    init(viewModel: SwitcherViewModel) {
        self.viewModel = viewModel
        super.init()
    }

    deinit {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
    }

    func toggle() {
        viewModel.toggle()
        viewModel.isVisible ? showPanel() : hidePanel()
    }

    private func showPanel() {
        let panel = window ?? makePanel()
        window = panel
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        installKeyMonitorIfNeeded()
    }

    private func hidePanel() {
        window?.orderOut(nil)
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 320),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque = false
        panel.hasShadow = true
        panel.backgroundColor = .clear
        panel.contentViewController = NSHostingController(rootView: SwitcherView(viewModel: viewModel))
        return panel
    }

    private func installKeyMonitorIfNeeded() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let shouldConsume = MainActor.assumeIsolated { () -> Bool in
                guard let self else { return false }
                guard self.viewModel.isVisible else { return false }
                switch keyCode {
                case 36:
                    Task { @MainActor in await self.commitSelection() }
                    return true
                case 53:
                    self.viewModel.cancel()
                    self.hidePanel()
                    return true
                case 48, 125:
                    self.viewModel.selectNext()
                    return true
                case 126:
                    self.viewModel.selectPrevious()
                    return true
                default:
                    return false
                }
            }
            return shouldConsume ? nil : event
        }
    }

    private func commitSelection() async {
        await viewModel.commitSelection()
        if !viewModel.isVisible {
            hidePanel()
        }
    }
}
