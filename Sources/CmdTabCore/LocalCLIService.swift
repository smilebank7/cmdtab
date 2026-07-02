import Foundation

public struct CLIArgumentRouter: Sendable {
    public static let ignoredAppLaunchPrefixes = ["-psn_"]
    public static let ignoredAppLaunchOptionsWithValues = [
        "-ApplePersistenceIgnoreState",
        "--ApplePersistenceIgnoreState",
        "-NSDocumentRevisionsDebugMode",
        "--NSDocumentRevisionsDebugMode",
    ]

    public init() {}

    public func requestArguments(from processArguments: [String]) -> [String]? {
        let executable = processArguments.first ?? "cmdtab"
        let cliTokens = filteredCLITokens(from: Array(processArguments.dropFirst()))
        guard !cliTokens.isEmpty else { return nil }
        return [executable] + cliTokens
    }

    private func filteredCLITokens(from tokens: [String]) -> [String] {
        var filtered: [String] = []
        var index = 0
        while index < tokens.count {
            let token = tokens[index].trimmingCharacters(in: .whitespacesAndNewlines)
            if token.isEmpty {
                index += 1
                continue
            }
            if Self.ignoredAppLaunchPrefixes.contains(where: { token.hasPrefix($0) }) {
                index += 1
                continue
            }
            if Self.ignoredAppLaunchOptionsWithValues.contains(token) {
                index += 2
                continue
            }
            filtered.append(token)
            index += 1
        }
        return filtered
    }
}

public struct LocalCLIService: CLIService, Sendable {
    public static let schemaVersion = CLIResponse.currentSchemaVersion
    public static let supportedCommands = ["diagnostics", "help", "version"]

    public var appVersion: String
    public var buildNumber: String
    public var macOSVersion: String
    public var settings: SettingsStore
    public var permissions: [PermissionDiagnostic]
    public var generatedAt: Date

    public init(
        appVersion: String = "0.0.0",
        buildNumber: String = "0",
        macOSVersion: String = "unknown",
        settings: SettingsStore = .defaults,
        permissions: [PermissionDiagnostic] = Self.defaultPermissionDiagnostics,
        generatedAt: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.appVersion = appVersion
        self.buildNumber = buildNumber
        self.macOSVersion = macOSVersion
        self.settings = settings
        self.permissions = permissions.sorted { $0.code < $1.code }
        self.generatedAt = generatedAt
    }

    public static let defaultPermissionDiagnostics = [
        PermissionDiagnostic(permission: .accessibility, state: .unknown),
        PermissionDiagnostic(permission: .screenRecording, state: .unknown),
        PermissionDiagnostic.inputMonitoringNotRequired
    ]

    public func execute(_ request: CLIRequest) async -> CLIResponse {
        executeSynchronously(request)
    }

    public func executeSynchronously(_ request: CLIRequest) -> CLIResponse {
        let parseResult = parsedCommand(from: request.arguments)
        guard let command = parseResult.command else {
            return failure(
                code: "cli.invalidRequest",
                message: "A command is required.",
                remediation: "Run cmdtab help to list supported commands.",
                details: ["supportedCommands": Self.supportedCommands.joined(separator: ",")]
            )
        }

        guard Self.supportedCommands.contains(command) else {
            return failure(
                code: "cli.unsupportedCommand",
                message: "Unsupported command: \(command).",
                remediation: "Run cmdtab help to list supported commands.",
                details: [
                    "command": command,
                    "supportedCommands": Self.supportedCommands.joined(separator: ",")
                ]
            )
        }

        guard parseResult.remainingArguments.isEmpty else {
            return failure(
                code: "cli.invalidRequest",
                message: "The command does not accept additional arguments.",
                remediation: "Run cmdtab help to list supported commands.",
                details: [
                    "command": command,
                    "unexpectedArguments": parseResult.remainingArguments.joined(separator: ",")
                ]
            )
        }

        switch command {
        case "version":
            return success(payload: versionPayload(command: command))
        case "diagnostics":
            return success(payload: diagnosticsPayload(environment: request.environment, command: command))
        case "help":
            return success(payload: helpPayload(command: command))
        default:
            preconditionFailure("Supported command dispatch drifted from supportedCommands.")
        }
    }
    public func releaseDiagnostics(environment: [String: String] = [:]) -> ReleaseDiagnostics {
        ReleaseDiagnostics(
            appVersion: appVersion,
            buildNumber: buildNumber,
            macOSVersion: macOSVersion,
            permissions: permissions,
            settings: SettingsStore.fromEnvironment(environment, fallback: settings),
            generatedAt: generatedAt
        )
    }

    private func success(payload: [String: String]) -> CLIResponse {
        CLIResponse(schemaVersion: Self.schemaVersion, exitCode: 0, payload: payload, error: nil)
    }

    private func failure(code: String, message: String, remediation: String, details: [String: String]) -> CLIResponse {
        CLIResponse(
            schemaVersion: Self.schemaVersion,
            exitCode: 64,
            payload: [
                "schemaVersion": String(Self.schemaVersion),
                "status": "error"
            ],
            error: CLIErrorSchema(code: code, message: message, remediation: remediation, details: details)
        )
    }

    private func versionPayload(command: String) -> [String: String] {
        basePayload(command: command).merging([
            "appVersion": appVersion,
            "buildNumber": buildNumber
        ]) { _, new in new }
    }

    private func helpPayload(command: String) -> [String: String] {
        basePayload(command: command).merging([
            "usage": "cmdtab <version|diagnostics|help>",
            "commands": Self.supportedCommands.joined(separator: ",")
        ]) { _, new in new }
    }

    private func diagnosticsPayload(environment: [String: String], command: String) -> [String: String] {
        let diagnostics = releaseDiagnostics(environment: environment)
        var payload = basePayload(command: command)
        payload["appVersion"] = diagnostics.appVersion
        payload["buildNumber"] = diagnostics.buildNumber
        payload["macOSVersion"] = diagnostics.macOSVersion
        payload["generatedAt"] = Self.iso8601String(from: diagnostics.generatedAt)
        payload["settingsReady"] = String(diagnostics.settingsReadyForRegistration)
        payload["permissionsReady"] = String(diagnostics.permissionsReadyForRelease)
        payload["readyForRelease"] = String(diagnostics.isReadyForRelease)
        payload["readinessBlockers"] = diagnostics.readinessBlockerCodes.joined(separator: ",")
        payload["permissionStates"] = diagnostics.permissions
            .map { "\($0.permission.rawValue)=\($0.state.rawValue)" }
            .joined(separator: ",")

        diagnostics.settings.dictionaryRepresentation.forEach { key, value in
            payload["settings.\(key)"] = value
        }
        return payload
    }

    private func basePayload(command: String) -> [String: String] {
        [
            "schemaVersion": String(Self.schemaVersion),
            "command": command,
            "status": "ok"
        ]
    }

    private func parsedCommand(from arguments: [String]) -> (command: String?, remainingArguments: [String]) {
        var tokens = arguments.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !tokens.isEmpty else { return (nil, []) }

        if tokens[0].lowercased().hasSuffix("cmdtab") {
            tokens.removeFirst()
        }

        guard let rawCommand = tokens.first else { return (nil, []) }
        let command = normalizedCommand(rawCommand)
        return (command, Array(tokens.dropFirst()))
    }

    private func normalizedCommand(_ command: String) -> String {
        switch command.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "--help", "-h":
            return "help"
        case "--version", "-v":
            return "version"
        default:
            return command.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        }
    }

    private static func iso8601String(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}
