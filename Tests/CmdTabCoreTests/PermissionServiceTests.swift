import Foundation
import XCTest
@testable import CmdTabCore

final class PermissionServiceTests: XCTestCase {
    func testClosurePermissionServiceMapsAccessibilityGrantedAndDeniedStates() async {
        let denied = ClosurePermissionService(
            accessibilityStatus: { false },
            screenRecordingStatus: { true },
            requestAccessibility: { true },
            requestScreenRecording: { true }
        )
        let deniedAccessibilityRequest = await denied.request(.accessibility)
        XCTAssertEqual(denied.status(for: .accessibility), .denied)
        XCTAssertEqual(deniedAccessibilityRequest, .granted)

        let granted = ClosurePermissionService(
            accessibilityStatus: { true },
            screenRecordingStatus: { false },
            requestAccessibility: { false },
            requestScreenRecording: { false }
        )
        let grantedAccessibilityRequest = await granted.request(.accessibility)
        XCTAssertEqual(granted.status(for: .accessibility), .granted)
        XCTAssertEqual(grantedAccessibilityRequest, .denied)
    }

    func testClosurePermissionServiceMapsScreenRecordingGrantedAndDeniedStates() async {
        let denied = ClosurePermissionService(
            accessibilityStatus: { true },
            screenRecordingStatus: { false },
            requestAccessibility: { true },
            requestScreenRecording: { true }
        )
        let deniedScreenRecordingRequest = await denied.request(.screenRecording)
        XCTAssertEqual(denied.status(for: .screenRecording), .denied)
        XCTAssertEqual(deniedScreenRecordingRequest, .granted)

        let granted = ClosurePermissionService(
            accessibilityStatus: { false },
            screenRecordingStatus: { true },
            requestAccessibility: { false },
            requestScreenRecording: { false }
        )
        let grantedScreenRecordingRequest = await granted.request(.screenRecording)
        XCTAssertEqual(granted.status(for: .screenRecording), .granted)
        XCTAssertEqual(grantedScreenRecordingRequest, .denied)
    }

    func testInputMonitoringRemainsUnknownWhenNoPublicStatusIsAvailable() async {
        let service = ClosurePermissionService(
            accessibilityStatus: { true },
            screenRecordingStatus: { true },
            requestAccessibility: { true },
            requestScreenRecording: { true }
        )

        let inputMonitoringRequest = await service.request(.inputMonitoring)
        XCTAssertEqual(service.status(for: .inputMonitoring), .unknown)
        XCTAssertEqual(inputMonitoringRequest, .unknown)
    }

    func testDiagnosticsCoverEveryPermissionInStableOrder() {
        let service = ClosurePermissionService(
            accessibilityStatus: { true },
            screenRecordingStatus: { false },
            requestAccessibility: { true },
            requestScreenRecording: { false }
        )

        let diagnostics = service.diagnostics()

        XCTAssertEqual(diagnostics.map(\.permission), [.accessibility, .screenRecording, .inputMonitoring])
        XCTAssertEqual(diagnostics.map(\.state), [.granted, .denied, .unknown])
        XCTAssertEqual(diagnostics.map(\.code), [
            "permission.accessibility.granted",
            "permission.screenRecording.denied",
            "permission.inputMonitoring.unknown",
        ])
        XCTAssertEqual(diagnostics[0].remediation, "No action is required.")
        XCTAssertEqual(diagnostics[1].remediation, "Open System Settings and grant screenRecording permission to CmdTab.")
    }

    func testMacPermissionServiceUsesInjectedChecksForDeterministicStatusRequestAndDiagnostics() async {
        let unavailable = MacPermissionService(checks: MacPermissionService.PermissionChecks(
            accessibilityTrusted: { _ in false },
            screenRecordingPreflight: { false },
            requestScreenRecording: { false }
        ))

        let accessibilityRequest = await unavailable.request(.accessibility)
        let screenRecordingRequest = await unavailable.request(.screenRecording)
        let diagnostics = unavailable.diagnostics()

        XCTAssertEqual(unavailable.status(for: .accessibility), .notDetermined)
        XCTAssertEqual(unavailable.status(for: .screenRecording), .notDetermined)
        XCTAssertEqual(unavailable.status(for: .inputMonitoring), .unknown)
        XCTAssertEqual(accessibilityRequest, .denied)
        XCTAssertEqual(screenRecordingRequest, .denied)
        XCTAssertEqual(diagnostics.map(\.code), [
            "permission.accessibility.notDeterminedOrDenied",
            "permission.screenRecording.notDeterminedOrDenied",
            "permission.inputMonitoring.notRequired",
        ])

        let available = MacPermissionService(checks: MacPermissionService.PermissionChecks(
            accessibilityTrusted: { _ in true },
            screenRecordingPreflight: { true },
            requestScreenRecording: { true }
        ))

        let availableAccessibilityRequest = await available.request(.accessibility)
        let availableScreenRecordingRequest = await available.request(.screenRecording)

        XCTAssertEqual(available.status(for: .accessibility), .granted)
        XCTAssertEqual(available.status(for: .screenRecording), .granted)
        XCTAssertEqual(availableAccessibilityRequest, .granted)
        XCTAssertEqual(availableScreenRecordingRequest, .granted)
    }

    func testMacPermissionServiceExposesAccessibilityAndScreenRecordingOnboardingRoutes() throws {
        let service = MacPermissionService()

        let accessibility = try XCTUnwrap(service.settingsRoute(for: .accessibility))
        XCTAssertEqual(accessibility.permission, .accessibility)
        XCTAssertFalse(accessibility.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertFalse(accessibility.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertEqual(accessibility.url.scheme, "x-apple.systempreferences")
        XCTAssertTrue(accessibility.url.absoluteString.contains("Privacy_Accessibility"))

        let screenRecording = try XCTUnwrap(service.settingsRoute(for: .screenRecording))
        XCTAssertEqual(screenRecording.permission, .screenRecording)
        XCTAssertFalse(screenRecording.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertFalse(screenRecording.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        XCTAssertEqual(screenRecording.url.scheme, "x-apple.systempreferences")
        XCTAssertTrue(screenRecording.url.absoluteString.contains("Privacy_ScreenCapture"))

        XCTAssertNil(service.settingsRoute(for: .inputMonitoring))
    }

    func testScreenCapturePreviewServiceChecksPermissionBeforeCache() async throws {
        let permission = MutablePermissionService(screenRecordingState: .granted)
        let captures = CaptureCounter()
        let window = WindowModel(
            id: 42,
            title: "Fixture",
            applicationName: "Fixture",
            processIdentifier: 100,
            bounds: WindowBounds(x: 0, y: 0, width: 200, height: 100),
            orderIndex: 0
        )
        let service = ScreenCapturePreviewService(
            permissionService: permission,
            maximumPixelDimension: 64,
            capturePreview: { window, maximumPixelDimension in
                captures.increment()
                return WindowPreview(
                    windowID: window.id,
                    size: window.bounds,
                    imageData: Data([0x89, 0x50, 0x4E, 0x47]),
                    pixelWidth: maximumPixelDimension,
                    pixelHeight: 32,
                    contentType: "image/png"
                )
            }
        )

        let firstPreview = try await service.preview(for: window)
        XCTAssertTrue(firstPreview.hasImage)
        XCTAssertEqual(captures.value, 1)

        permission.screenRecordingState = .denied
        let deniedPreview = try await service.preview(for: window)
        XCTAssertFalse(deniedPreview.hasImage)
        XCTAssertEqual(deniedPreview.unavailableReason, "Screen Recording permission is required for window thumbnails.")
        XCTAssertEqual(captures.value, 1)

        permission.screenRecordingState = .granted
        let refreshedPreview = try await service.preview(for: window)
        XCTAssertTrue(refreshedPreview.hasImage)
        XCTAssertEqual(captures.value, 2)
    }
}

private struct ClosurePermissionService: PermissionService {
    var accessibilityStatus: @Sendable () -> Bool
    var screenRecordingStatus: @Sendable () -> Bool
    var requestAccessibility: @Sendable () async -> Bool
    var requestScreenRecording: @Sendable () async -> Bool

    func status(for permission: PermissionKind) -> PermissionState {
        switch permission {
        case .accessibility:
            return accessibilityStatus() ? .granted : .denied
        case .screenRecording:
            return screenRecordingStatus() ? .granted : .denied
        case .inputMonitoring:
            return .unknown
        }
    }

    func request(_ permission: PermissionKind) async -> PermissionState {
        switch permission {
        case .accessibility:
            return await requestAccessibility() ? .granted : .denied
        case .screenRecording:
            return await requestScreenRecording() ? .granted : .denied
        case .inputMonitoring:
            return .unknown
        }
    }

    func diagnostics() -> [PermissionDiagnostic] {
        [.accessibility, .screenRecording, .inputMonitoring].map { permission in
            PermissionDiagnostic(permission: permission, state: status(for: permission))
        }
    }
}

private final class MutablePermissionService: PermissionService, @unchecked Sendable {
    private let lock = NSLock()
    private var screenRecording: PermissionState

    init(screenRecordingState: PermissionState) {
        self.screenRecording = screenRecordingState
    }

    var screenRecordingState: PermissionState {
        get {
            lock.lock()
            let state = screenRecording
            lock.unlock()
            return state
        }
        set {
            lock.lock()
            screenRecording = newValue
            lock.unlock()
        }
    }

    func status(for permission: PermissionKind) -> PermissionState {
        switch permission {
        case .accessibility:
            return .granted
        case .screenRecording:
            return screenRecordingState
        case .inputMonitoring:
            return .unknown
        }
    }

    func request(_ permission: PermissionKind) async -> PermissionState {
        status(for: permission)
    }

    func diagnostics() -> [PermissionDiagnostic] {
        [.accessibility, .screenRecording, .inputMonitoring].map { permission in
            PermissionDiagnostic(permission: permission, state: status(for: permission))
        }
    }
}

private final class CaptureCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.lock()
        let current = count
        lock.unlock()
        return current
    }

    func increment() {
        lock.lock()
        count += 1
        lock.unlock()
    }
}
