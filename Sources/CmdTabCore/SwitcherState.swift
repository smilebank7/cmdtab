import Foundation

public struct SwitcherState: Codable, Equatable, Sendable {
    public var windows: [WindowModel]
    public var selectedWindowID: WindowModel.ID?
    public var isVisible: Bool

    public init(windows: [WindowModel] = [], selectedWindowID: WindowModel.ID? = nil, isVisible: Bool = false) {
        self.windows = windows
        self.selectedWindowID = selectedWindowID ?? windows.first?.id
        self.isVisible = isVisible
    }

    public var selectedWindow: WindowModel? {
        guard let selectedWindowID else { return nil }
        return windows.first { $0.id == selectedWindowID }
    }

    public func showing(windows newWindows: [WindowModel]) -> SwitcherState {
        let preferredSelection = selectedWindowID.flatMap { id in newWindows.contains { $0.id == id } ? id : nil }
        return SwitcherState(windows: newWindows, selectedWindowID: preferredSelection ?? newWindows.first?.id, isVisible: true)
    }

    public func hiding() -> SwitcherState {
        var copy = self
        copy.isVisible = false
        return copy
    }

    public func selectingNext(wraps: Bool = true) -> SwitcherState {
        selecting(offset: 1, wraps: wraps)
    }

    public func selectingPrevious(wraps: Bool = true) -> SwitcherState {
        selecting(offset: -1, wraps: wraps)
    }

    private func selecting(offset: Int, wraps: Bool) -> SwitcherState {
        guard !windows.isEmpty else { return self }
        let currentIndex = selectedWindowID.flatMap { id in windows.firstIndex { $0.id == id } } ?? 0
        let proposedIndex = currentIndex + offset
        let nextIndex: Int
        if wraps {
            nextIndex = (proposedIndex % windows.count + windows.count) % windows.count
        } else {
            nextIndex = min(max(proposedIndex, 0), windows.count - 1)
        }
        var copy = self
        copy.selectedWindowID = windows[nextIndex].id
        return copy
    }
}

public enum FocusFailureCode: String, Codable, CaseIterable, Sendable {
    case accessibilityDenied
    case appProcessUnavailable
    case windowNotFound
    case focusRefused
    case unsupportedWindow
}

public struct FocusFailure: Error, Codable, Equatable, Sendable {
    public var code: FocusFailureCode
    public var message: String
    public var remediation: String

    public init(code: FocusFailureCode, message: String, remediation: String) {
        self.code = code
        self.message = message
        self.remediation = remediation
    }

    public static func accessibilityDenied() -> FocusFailure {
        FocusFailure(
            code: .accessibilityDenied,
            message: "Accessibility permission is required to focus a specific window.",
            remediation: "Grant Accessibility permission to CmdTab in System Settings."
        )
    }

    public static func appProcessUnavailable(pid: Int32) -> FocusFailure {
        FocusFailure(
            code: .appProcessUnavailable,
            message: "The owning app process is not available: \(pid).",
            remediation: "Refresh the window list and try again."
        )
    }

    public static func windowNotFound(title: String) -> FocusFailure {
        FocusFailure(
            code: .windowNotFound,
            message: "The requested window could not be found: \(title).",
            remediation: "Refresh the switcher and select a visible window."
        )
    }

    public static func focusRefused(title: String) -> FocusFailure {
        FocusFailure(
            code: .focusRefused,
            message: "macOS refused to focus the selected window: \(title).",
            remediation: "Try selecting the app directly or grant Accessibility permission again."
        )
    }

    public static func unsupportedWindow(title: String) -> FocusFailure {
        FocusFailure(
            code: .unsupportedWindow,
            message: "The selected window cannot be focused reliably: \(title).",
            remediation: "Select another visible window or refresh the switcher."
        )
    }
}
