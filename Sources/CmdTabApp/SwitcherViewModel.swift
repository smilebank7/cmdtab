import CmdTabCore
import Foundation

@MainActor
final class SwitcherViewModel: ObservableObject {
    @Published private(set) var state = SwitcherState()
    @Published private(set) var focusError: FocusFailure?
    @Published private(set) var previews: [WindowModel.ID: WindowPreview] = [:]

    private let windowProvider: MacWindowModelProvider
    private let previewService: PreviewService
    private let focusService: FocusService
    private let settings: SettingsStore
    private var previewTasks: [Task<Void, Never>] = []

    init(
        windowProvider: MacWindowModelProvider = MacWindowModelProvider(),
        previewService: PreviewService = ScreenCapturePreviewService(),
        focusService: FocusService = MacFocusService(),
        settings: SettingsStore = .defaults
    ) {
        self.windowProvider = windowProvider
        self.previewService = previewService
        self.focusService = focusService
        self.settings = settings
    }

    deinit {
        previewTasks.forEach { $0.cancel() }
    }

    var windows: [WindowModel] { state.windows }
    var selectedWindowID: WindowModel.ID? { state.selectedWindowID }
    var isVisible: Bool { state.isVisible }

    func preview(for windowID: WindowModel.ID) -> WindowPreview? {
        previews[windowID]
    }

    func toggle() {
        if state.isVisible {
            cancel()
        } else {
            show()
        }
    }

    func show() {
        let windows = windowProvider.orderedWindows(
            includeMinimized: settings.includeMinimizedWindows,
            orderingMode: settings.orderingMode
        )
        state = state.showing(windows: windows)
        focusError = nil
        previews = [:]
        startPreviewLoading(for: windows)
    }

    func cancel() {
        state = state.hiding()
        cancelPreviewLoading()
    }

    func selectNext() {
        state = state.selectingNext()
    }

    func selectPrevious() {
        state = state.selectingPrevious()
    }

    func commitSelection() async {
        guard let selectedWindow = state.selectedWindow else {
            cancel()
            return
        }
        do {
            try await focusService.focus(window: selectedWindow)
            focusError = nil
            cancel()
        } catch let failure as FocusFailure {
            focusError = failure
        } catch {
            focusError = FocusFailure.focusRefused(title: selectedWindow.title)
        }
    }

    private func startPreviewLoading(for windows: [WindowModel]) {
        cancelPreviewLoading()
        guard settings.showPreviews else { return }

        previewTasks = windows.map { window in
            Task { [previewService] in
                let preview: WindowPreview
                do {
                    preview = try await previewService.preview(for: window)
                } catch {
                    preview = WindowPreview(
                        windowID: window.id,
                        size: window.bounds,
                        unavailableReason: "Window thumbnail capture failed: \(error.localizedDescription)"
                    )
                }
                storePreview(preview)
            }
        }
    }

    private func storePreview(_ preview: WindowPreview) {
        guard state.windows.contains(where: { $0.id == preview.windowID }) else { return }
        previews[preview.windowID] = preview
    }

    private func cancelPreviewLoading() {
        previewTasks.forEach { $0.cancel() }
        previewTasks = []
    }
}
