import XCTest
@testable import CmdTabCore

final class DiagnosticsTests: XCTestCase {
    func testPermissionStateFeatureEligibility() {
        XCTAssertTrue(PermissionState.granted.allowsFeatureUse)
        XCTAssertFalse(PermissionState.unknown.allowsFeatureUse)
        XCTAssertFalse(PermissionState.notDetermined.allowsFeatureUse)
        XCTAssertFalse(PermissionState.denied.allowsFeatureUse)
        XCTAssertFalse(PermissionState.restricted.allowsFeatureUse)
    }

    func testPermissionDiagnosticDefaultsAreDeterministic() {
        let diagnostic = PermissionDiagnostic(permission: .accessibility, state: .denied)

        XCTAssertEqual(diagnostic.permission, .accessibility)
        XCTAssertEqual(diagnostic.state, .denied)
        XCTAssertEqual(diagnostic.code, "permission.accessibility.denied")
        XCTAssertEqual(diagnostic.message, "accessibility permission is denied.")
        XCTAssertEqual(diagnostic.remediation, "Open System Settings and grant accessibility permission to CmdTab.")
    }

    func testCLIErrorSchemaDictionaryIncludesDetailsAndStableFields() {
        let error = CLIErrorSchema(
            code: "permission.accessibility.denied",
            message: "Accessibility permission is denied.",
            remediation: "Enable Accessibility for CmdTab in System Settings.",
            details: ["permission": "accessibility"]
        )

        XCTAssertEqual(error.dictionaryRepresentation["permission"], "accessibility")
        XCTAssertEqual(error.dictionaryRepresentation["code"], "permission.accessibility.denied")
        XCTAssertEqual(error.dictionaryRepresentation["message"], "Accessibility permission is denied.")
        XCTAssertEqual(error.dictionaryRepresentation["remediation"], "Enable Accessibility for CmdTab in System Settings.")
    }

    func testCLIResponseSuccessRequiresZeroExitAndNoError() {
        let success = CLIResponse(exitCode: 0, payload: ["status": "ok"])
        let failureExit = CLIResponse(exitCode: 2, payload: ["status": "failed"])
        let failureError = CLIResponse(
            exitCode: 0,
            error: CLIErrorSchema(code: "invalid", message: "Invalid request.", remediation: "Retry with supported arguments.")
        )

        XCTAssertTrue(success.succeeded)
        XCTAssertFalse(failureExit.succeeded)
        XCTAssertFalse(failureError.succeeded)
    }

    func testReleaseDiagnosticsSortPermissionsAndExposeBlockingIssues() {
        let generatedAt = Date(timeIntervalSince1970: 123)
        let denied = PermissionDiagnostic(permission: .screenRecording, state: .denied)
        let granted = PermissionDiagnostic(permission: .accessibility, state: .granted)
        let unknown = PermissionDiagnostic(permission: .inputMonitoring, state: .unknown)

        let diagnostics = ReleaseDiagnostics(
            appVersion: "0.1.0",
            buildNumber: "7",
            macOSVersion: "14.0",
            permissions: [denied, granted, unknown],
            settings: .defaults,
            generatedAt: generatedAt
        )

        XCTAssertEqual(diagnostics.permissions.map(\.code), [
            "permission.accessibility.granted",
            "permission.inputMonitoring.unknown",
            "permission.screenRecording.denied",
        ])
        XCTAssertEqual(diagnostics.blockingIssues.map(\.code), [
            "permission.inputMonitoring.unknown",
            "permission.screenRecording.denied",
        ])
        XCTAssertFalse(diagnostics.isReadyForRelease)
        XCTAssertEqual(diagnostics.generatedAt, generatedAt)
    }

    func testInputMonitoringNotRequiredIsVisibleButNotReleaseBlocking() {
        let diagnostics = ReleaseDiagnostics(
            appVersion: "0.1.0",
            buildNumber: "9",
            macOSVersion: "14.0",
            permissions: [
                PermissionDiagnostic(permission: .accessibility, state: .granted),
                PermissionDiagnostic(permission: .screenRecording, state: .granted),
                .inputMonitoringNotRequired,
            ]
        )

        XCTAssertEqual(diagnostics.permissions.map(\.code), [
            "permission.accessibility.granted",
            "permission.inputMonitoring.notRequired",
            "permission.screenRecording.granted",
        ])
        XCTAssertEqual(diagnostics.blockingIssues, [])
        XCTAssertTrue(diagnostics.isReadyForRelease)
    }

    func testInputMonitoringNotRequiredExemptionRequiresMatchingPermissionAndState() {
        let forged = PermissionDiagnostic(
            permission: .screenRecording,
            state: .denied,
            code: PermissionDiagnostic.inputMonitoringNotRequired.code,
            message: "Forged exemption",
            remediation: "Should still block."
        )
        let diagnostics = ReleaseDiagnostics(
            appVersion: "0.1.0",
            buildNumber: "9",
            macOSVersion: "14.0",
            permissions: [forged]
        )

        XCTAssertEqual(diagnostics.blockingIssues, [forged])
        XCTAssertFalse(diagnostics.isReadyForRelease)
    }

    func testReleaseDiagnosticsFlagsPlaceholderMetadata() {
        let diagnostics = ReleaseDiagnostics(
            appVersion: "0.0.0",
            buildNumber: "0",
            macOSVersion: "unknown",
            permissions: [
                PermissionDiagnostic(permission: .accessibility, state: .granted),
                PermissionDiagnostic(permission: .screenRecording, state: .granted),
                .inputMonitoringNotRequired,
            ]
        )

        XCTAssertEqual(diagnostics.metadataIssueCodes, [
            "release.appVersion.missing",
            "release.buildNumber.missing",
            "release.macOSVersion.missing",
        ])
        XCTAssertEqual(diagnostics.readinessBlockerCodes, [
            "release.appVersion.missing",
            "release.buildNumber.missing",
            "release.macOSVersion.missing",
        ])
        XCTAssertFalse(diagnostics.isReadyForRelease)
    }

    func testReleaseDiagnosticsReadyWhenAllPermissionsAreGranted() {
        let diagnostics = ReleaseDiagnostics(
            appVersion: "0.1.0",
            buildNumber: "8",
            macOSVersion: "14.0",
            permissions: [
                PermissionDiagnostic(permission: .accessibility, state: .granted),
                PermissionDiagnostic(permission: .screenRecording, state: .granted),
                PermissionDiagnostic(permission: .inputMonitoring, state: .granted),
            ]
        )

        XCTAssertEqual(diagnostics.blockingIssues, [])
        XCTAssertTrue(diagnostics.isReadyForRelease)
    }

    func testCleanRoomComplianceRequiresOriginalSourcesAndNoCopiedMaterial() {
        let compliant = IPCompliance.cleanRoomAuthored(by: "CmdTab contributor", notes: "Skeleton only")
        let nonCompliant = IPCompliance(
            contributor: "CmdTab contributor",
            sources: [],
            introducedDependencies: ["UnexpectedKit"],
            copiedExternalMaterial: true,
            notes: "Rejected fixture"
        )

        XCTAssertTrue(compliant.isCompliant)
        XCTAssertEqual(compliant.sources.map(\.kind), [.originalAuthorship])
        XCTAssertFalse(nonCompliant.isCompliant)
        XCTAssertEqual(nonCompliant.introducedDependencies, ["UnexpectedKit"])
    }
}
