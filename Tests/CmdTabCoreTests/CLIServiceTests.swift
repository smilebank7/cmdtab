import XCTest
@testable import CmdTabCore

final class CLIServiceTests: XCTestCase {
    func testVersionCommandReturnsVersionedJSONPayload() async throws {
        let service = LocalCLIService(appVersion: "1.2.3", buildNumber: "45", macOSVersion: "14.5")

        let response = await service.execute(CLIRequest(arguments: ["cmdtab", "version"]))

        XCTAssertTrue(response.succeeded)
        XCTAssertEqual(response.schemaVersion, 1)
        XCTAssertEqual(response.payload["schemaVersion"], "1")
        XCTAssertEqual(response.payload["command"], "version")
        XCTAssertEqual(response.payload["appVersion"], "1.2.3")
        XCTAssertEqual(response.payload["buildNumber"], "45")

        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(response)) as? [String: Any]
        XCTAssertEqual(encoded?["schemaVersion"] as? Int, 1)
    }

    func testHelpCommandListsStableLocalCommands() async {
        let service = LocalCLIService()

        let response = await service.execute(CLIRequest(arguments: ["--help"]))

        XCTAssertTrue(response.succeeded)
        XCTAssertEqual(response.schemaVersion, 1)
        XCTAssertEqual(response.exitCode, 0)
        XCTAssertNil(response.error)
        XCTAssertEqual(response.payload["schemaVersion"], "1")
        XCTAssertEqual(response.payload["command"], "help")
        XCTAssertEqual(response.payload["usage"], "cmdtab <version|diagnostics|help>")
        XCTAssertEqual(response.payload["commands"], "diagnostics,help,version")
    }

    func testDiagnosticsCommandIncludesReadinessAndBlockers() async {
        let service = LocalCLIService(
            appVersion: "1.0.0",
            buildNumber: "9",
            macOSVersion: "14.5",
            settings: SettingsStore(activationChord: CmdTabKeyChord(key: "F19", modifiers: ["Command"])),
            permissions: [
                PermissionDiagnostic(permission: .accessibility, state: .granted),
                PermissionDiagnostic(permission: .screenRecording, state: .denied),
                PermissionDiagnostic(permission: .inputMonitoring, state: .granted),
            ],
            generatedAt: Date(timeIntervalSince1970: 1_704_067_200)
        )

        let response = await service.execute(CLIRequest(arguments: ["diagnostics"]))

        XCTAssertTrue(response.succeeded)
        XCTAssertEqual(response.schemaVersion, 1)
        XCTAssertEqual(response.exitCode, 0)
        XCTAssertNil(response.error)
        XCTAssertEqual(response.payload["schemaVersion"], "1")
        XCTAssertEqual(response.payload["appVersion"], "1.0.0")
        XCTAssertEqual(response.payload["buildNumber"], "9")
        XCTAssertEqual(response.payload["macOSVersion"], "14.5")
        XCTAssertEqual(response.payload["generatedAt"], "2024-01-01T00:00:00Z")
        XCTAssertEqual(response.payload["settingsReady"], "false")
        XCTAssertEqual(response.payload["permissionsReady"], "false")
        XCTAssertEqual(response.payload["readyForRelease"], "false")
        XCTAssertEqual(response.payload["settings.activationKey"], "F19")
        XCTAssertEqual(response.payload["permissionStates"], "accessibility=granted,inputMonitoring=granted,screenRecording=denied")
        XCTAssertEqual(response.payload["readinessBlockers"], "permission.screenRecording.denied,settings.unsupportedActivationKey")
    }

    func testDiagnosticsCommandReportsReadyWhenMetadataSettingsAndPermissionsAreReady() async {
        let service = LocalCLIService(
            appVersion: "1.0.0",
            buildNumber: "9",
            macOSVersion: "14.5",
            permissions: [
                PermissionDiagnostic(permission: .accessibility, state: .granted),
                PermissionDiagnostic(permission: .screenRecording, state: .granted),
                .inputMonitoringNotRequired,
            ]
        )

        let response = await service.execute(CLIRequest(arguments: ["diagnostics"]))

        XCTAssertTrue(response.succeeded)
        XCTAssertEqual(response.schemaVersion, 1)
        XCTAssertEqual(response.exitCode, 0)
        XCTAssertNil(response.error)
        XCTAssertEqual(response.payload["settingsReady"], "true")
        XCTAssertEqual(response.payload["permissionsReady"], "true")
        XCTAssertEqual(response.payload["readyForRelease"], "true")
        XCTAssertEqual(response.payload["readinessBlockers"], "")
    }

    func testUnsupportedCommandReturnsStableError() async {
        let service = LocalCLIService()

        let response = await service.execute(CLIRequest(arguments: ["launch"]))

        XCTAssertFalse(response.succeeded)
        XCTAssertEqual(response.schemaVersion, 1)
        XCTAssertEqual(response.exitCode, 64)
        XCTAssertEqual(response.payload["schemaVersion"], "1")
        XCTAssertEqual(response.error?.code, "cli.unsupportedCommand")
        XCTAssertEqual(response.error?.message, "Unsupported command: launch.")
        XCTAssertEqual(response.error?.remediation, "Run cmdtab help to list supported commands.")
        XCTAssertEqual(response.error?.details["command"], "launch")
        XCTAssertEqual(response.error?.details["supportedCommands"], "diagnostics,help,version")
    }

    func testEmptyAndExtraArgumentsReturnStableInvalidRequestErrors() async {
        let service = LocalCLIService()

        let empty = await service.execute(CLIRequest(arguments: []))
        XCTAssertFalse(empty.succeeded)
        XCTAssertEqual(empty.schemaVersion, 1)
        XCTAssertEqual(empty.exitCode, 64)
        XCTAssertEqual(empty.payload["schemaVersion"], "1")
        XCTAssertEqual(empty.payload["status"], "error")
        XCTAssertEqual(empty.error?.code, "cli.invalidRequest")
        XCTAssertEqual(empty.error?.message, "A command is required.")
        XCTAssertEqual(empty.error?.remediation, "Run cmdtab help to list supported commands.")
        XCTAssertEqual(empty.error?.details["supportedCommands"], "diagnostics,help,version")

        let extra = await service.execute(CLIRequest(arguments: ["version", "extra"]))
        XCTAssertFalse(extra.succeeded)
        XCTAssertEqual(extra.schemaVersion, 1)
        XCTAssertEqual(extra.exitCode, 64)
        XCTAssertEqual(extra.payload["schemaVersion"], "1")
        XCTAssertEqual(extra.payload["status"], "error")
        XCTAssertEqual(extra.error?.code, "cli.invalidRequest")
        XCTAssertEqual(extra.error?.message, "The command does not accept additional arguments.")
        XCTAssertEqual(extra.error?.remediation, "Run cmdtab help to list supported commands.")
        XCTAssertEqual(extra.error?.details["command"], "version")
        XCTAssertEqual(extra.error?.details["unexpectedArguments"], "extra")
    }

    func testDiagnosticsCommandReportsMetadataSettingsAndPermissionReadinessBlockers() async {
        let service = LocalCLIService(
            appVersion: "0.0.0",
            buildNumber: "0",
            macOSVersion: "unknown",
            settings: SettingsStore(activationChord: CmdTabKeyChord(key: "Space", modifiers: [])),
            permissions: [
                PermissionDiagnostic(permission: .accessibility, state: .restricted),
                PermissionDiagnostic(permission: .screenRecording, state: .notDetermined),
                .inputMonitoringNotRequired,
            ]
        )

        let response = await service.execute(CLIRequest(arguments: ["diagnostics"]))

        XCTAssertTrue(response.succeeded)
        XCTAssertEqual(response.payload["settingsReady"], "false")
        XCTAssertEqual(response.payload["permissionsReady"], "false")
        XCTAssertEqual(response.payload["readyForRelease"], "false")
        XCTAssertEqual(response.payload["readinessBlockers"], [
            "permission.accessibility.restricted",
            "permission.screenRecording.notDetermined",
            "release.appVersion.missing",
            "release.buildNumber.missing",
            "release.macOSVersion.missing",
            "settings.missingActivationModifier",
        ].joined(separator: ","))
    }

    func testCLIArgumentRouterIgnoresKnownAppLaunchArguments() {
        let router = CLIArgumentRouter()

        XCTAssertNil(router.requestArguments(from: ["CmdTab", "-psn_0_12345"]))
        XCTAssertNil(router.requestArguments(from: ["CmdTab", "-ApplePersistenceIgnoreState", "YES"]))
        XCTAssertEqual(
            router.requestArguments(from: ["CmdTab", "-psn_0_12345", "diagnostics"]),
            ["CmdTab", "diagnostics"]
        )
        XCTAssertEqual(
            router.requestArguments(from: ["CmdTab", "launch"]),
            ["CmdTab", "launch"]
        )
    }
}
