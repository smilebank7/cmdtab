import AppKit
import CmdTabCore
import Darwin
import Foundation

@main
@MainActor
enum CmdTabMain {
    private static var delegate: AppDelegate?

    static func main() {
        if let cliArguments = CLIArgumentRouter().requestArguments(from: CommandLine.arguments) {
            runCLI(arguments: cliArguments, environment: ProcessInfo.processInfo.environment)
        }

        let application = NSApplication.shared
        let delegate = AppDelegate()
        Self.delegate = delegate
        application.delegate = delegate
        application.setActivationPolicy(.regular)
        application.run()
    }

    private static func requiresLivePermissionDiagnostics(arguments: [String]) -> Bool {
        arguments.dropFirst().first?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "diagnostics"
    }

    private static func runCLI(arguments: [String], environment: [String: String]) -> Never {
        let permissions = requiresLivePermissionDiagnostics(arguments: arguments) ?
            MacPermissionService().diagnostics() :
            LocalCLIService.defaultPermissionDiagnostics
        let service = LocalCLIService(
            appVersion: bundleValue("CFBundleShortVersionString", defaultValue: "0.1.0"),
            buildNumber: bundleValue("CFBundleVersion", defaultValue: "0"),
            macOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            settings: SettingsStore.fromEnvironment(environment),
            permissions: permissions,
            generatedAt: Date()
        )
        let request = CLIRequest(arguments: arguments, environment: environment)
        let response = service.executeSynchronously(request)
        exit(writeJSON(response))
    }

    private static func bundleValue(_ key: String, defaultValue: String) -> String {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return defaultValue
        }
        return value
    }

    private static func writeJSON(_ response: CLIResponse) -> Int32 {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            var data = try encoder.encode(response)
            data.append(0x0A)
            FileHandle.standardOutput.write(data)
            return response.exitCode
        } catch {
            let fallback = #"{"schemaVersion":1,"exitCode":70,"payload":{"status":"error"},"error":{"code":"cli.encodingFailed","message":"Failed to encode CLI response.","remediation":"Report this CmdTab release diagnostics failure.","details":{}}}"# + "\n"
            FileHandle.standardError.write(Data(fallback.utf8))
            return 70
        }
    }
}
