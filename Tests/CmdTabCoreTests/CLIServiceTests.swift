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
        XCTAssertEqual(empty.error?.code, "cli.invalidRequest")
        XCTAssertEqual(empty.error?.message, "A command is required.")

        let extra = await service.execute(CLIRequest(arguments: ["version", "extra"]))
        XCTAssertEqual(extra.error?.code, "cli.invalidRequest")
        XCTAssertEqual(extra.error?.details["command"], "version")
        XCTAssertEqual(extra.error?.details["unexpectedArguments"], "extra")
    }
}
