import AppKit
import ApplicationServices
import Foundation

public final class MacPermissionService: PermissionService, @unchecked Sendable {
    public struct PermissionChecks: Sendable {
        public var accessibilityTrusted: @Sendable (_ prompt: Bool) -> Bool
        public var screenRecordingPreflight: @Sendable () -> Bool
        public var requestScreenRecording: @Sendable () -> Bool

        public init(
            accessibilityTrusted: @escaping @Sendable (_ prompt: Bool) -> Bool = { prompt in PermissionChecks.liveAccessibilityTrusted(prompt: prompt) },
            screenRecordingPreflight: @escaping @Sendable () -> Bool = { CGPreflightScreenCaptureAccess() },
            requestScreenRecording: @escaping @Sendable () -> Bool = { CGRequestScreenCaptureAccess() }
        ) {
            self.accessibilityTrusted = accessibilityTrusted
            self.screenRecordingPreflight = screenRecordingPreflight
            self.requestScreenRecording = requestScreenRecording
        }

        public static let live = PermissionChecks()

        public static func liveAccessibilityTrusted(prompt: Bool) -> Bool {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        }
    }

    public struct SettingsRoute: Codable, Equatable, Sendable {
        public var permission: PermissionKind
        public var url: URL
        public var label: String
        public var instructions: String

        public init(permission: PermissionKind, url: URL, label: String, instructions: String) {
            self.permission = permission
            self.url = url
            self.label = label
            self.instructions = instructions
        }
    }

    private let checks: PermissionChecks

    public init(checks: PermissionChecks = .live) {
        self.checks = checks
    }

    public func status(for permission: PermissionKind) -> PermissionState {
        switch permission {
        case .accessibility:
            return checks.accessibilityTrusted(false) ? .granted : .notDetermined
        case .screenRecording:
            return checks.screenRecordingPreflight() ? .granted : .notDetermined
        case .inputMonitoring:
            return .unknown
        }
    }

    public func request(_ permission: PermissionKind) async -> PermissionState {
        switch permission {
        case .accessibility:
            return checks.accessibilityTrusted(true) ? .granted : .denied
        case .screenRecording:
            return checks.requestScreenRecording() ? .granted : .denied
        case .inputMonitoring:
            return .unknown
        }
    }

    public func diagnostics() -> [PermissionDiagnostic] {
        PermissionKind.allCases.map { diagnostic(for: $0, state: status(for: $0)) }
    }

    public func diagnostic(for permission: PermissionKind) -> PermissionDiagnostic {
        diagnostic(for: permission, state: status(for: permission))
    }

    public func settingsRoute(for permission: PermissionKind) -> SettingsRoute? {
        switch permission {
        case .accessibility:
            return SettingsRoute(
                permission: permission,
                url: Self.accessibilitySettingsURL,
                label: "Open Accessibility Settings",
                instructions: "Open System Settings, choose Privacy & Security, then Accessibility, and enable CmdTab."
            )
        case .screenRecording:
            return SettingsRoute(
                permission: permission,
                url: Self.screenRecordingSettingsURL,
                label: "Open Screen Recording Settings",
                instructions: "Open System Settings, choose Privacy & Security, then Screen & System Audio Recording, and enable CmdTab."
            )
        case .inputMonitoring:
            return nil
        }
    }

    @discardableResult
    public func openSettings(for permission: PermissionKind) -> Bool {
        guard let route = settingsRoute(for: permission) else { return false }
        return NSWorkspace.shared.open(route.url)
    }

    public static let accessibilitySettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    public static let screenRecordingSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!


    private func diagnostic(for permission: PermissionKind, state: PermissionState) -> PermissionDiagnostic {
        switch permission {
        case .accessibility:
            switch state {
            case .granted:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.accessibility.granted",
                    message: "Accessibility permission is granted; CmdTab can observe keyboard-driven switching and focus windows.",
                    remediation: "No action is required."
                )
            case .denied:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.accessibility.denied",
                    message: "Accessibility permission was not granted after the prompt.",
                    remediation: "Open System Settings > Privacy & Security > Accessibility and enable CmdTab."
                )
            case .notDetermined:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.accessibility.notDeterminedOrDenied",
                    message: "Accessibility permission is not currently trusted. Public macOS APIs report only trusted or not trusted before prompting, so this may be not requested or denied.",
                    remediation: "Request Accessibility permission, or open System Settings > Privacy & Security > Accessibility and enable CmdTab."
                )
            case .restricted:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.accessibility.restricted",
                    message: "Accessibility permission is restricted by system policy.",
                    remediation: "Change the policy that prevents CmdTab from being enabled in Accessibility settings."
                )
            case .unknown:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.accessibility.unknown",
                    message: "Accessibility permission status could not be determined.",
                    remediation: "Recheck Accessibility permission and include diagnostics if the status remains unknown."
                )
            }
        case .screenRecording:
            switch state {
            case .granted:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.screenRecording.granted",
                    message: "Screen Recording permission is granted; CmdTab can capture window previews.",
                    remediation: "No action is required."
                )
            case .denied:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.screenRecording.denied",
                    message: "Screen Recording permission was not granted after the prompt.",
                    remediation: "Open System Settings > Privacy & Security > Screen & System Audio Recording and enable CmdTab."
                )
            case .notDetermined:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.screenRecording.notDeterminedOrDenied",
                    message: "Screen Recording permission is not currently available. Public macOS APIs report preflight success or failure before prompting, so this may be not requested or denied.",
                    remediation: "Request Screen Recording permission, or open System Settings > Privacy & Security > Screen & System Audio Recording and enable CmdTab."
                )
            case .restricted:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.screenRecording.restricted",
                    message: "Screen Recording permission is restricted by system policy.",
                    remediation: "Change the policy that prevents CmdTab from being enabled in Screen & System Audio Recording settings."
                )
            case .unknown:
                return PermissionDiagnostic(
                    permission: permission,
                    state: state,
                    code: "permission.screenRecording.unknown",
                    message: "Screen Recording permission status could not be determined.",
                    remediation: "Recheck Screen Recording permission and include diagnostics if the status remains unknown."
                )
            }
        case .inputMonitoring:
            return .inputMonitoringNotRequired
        }
    }
}
