import Foundation

public enum PermissionKind: String, Codable, CaseIterable, Sendable {
    case accessibility
    case screenRecording
    case inputMonitoring
}

public enum PermissionState: String, Codable, CaseIterable, Sendable {
    case unknown
    case notDetermined
    case denied
    case granted
    case restricted

    public var allowsFeatureUse: Bool { self == .granted }
}

public struct PermissionDiagnostic: Codable, Equatable, Sendable {
    public var permission: PermissionKind
    public var state: PermissionState
    public var code: String
    public var message: String
    public var remediation: String

    public init(permission: PermissionKind, state: PermissionState, code: String? = nil, message: String? = nil, remediation: String? = nil) {
        self.permission = permission
        self.state = state
        self.code = code ?? "permission.\(permission.rawValue).\(state.rawValue)"
        self.message = message ?? PermissionDiagnostic.defaultMessage(permission: permission, state: state)
        self.remediation = remediation ?? PermissionDiagnostic.defaultRemediation(permission: permission, state: state)
    }
    public static let inputMonitoringNotRequired = PermissionDiagnostic(
        permission: .inputMonitoring,
        state: .unknown,
        code: "permission.inputMonitoring.notRequired",
        message: "Input Monitoring permission is not checked by the MVP because CmdTab does not require it for the current permission flow.",
        remediation: "No Input Monitoring onboarding is provided. Keep this diagnostic visible if a future input path starts requiring the permission."
    )

    public var blocksRelease: Bool {
        let isInputMonitoringNotRequired = permission == .inputMonitoring &&
            state == .unknown &&
            code == Self.inputMonitoringNotRequired.code
        return !isInputMonitoringNotRequired && !state.allowsFeatureUse
    }


    public var dictionaryRepresentation: [String: String] {
        [
            "permission": permission.rawValue,
            "state": state.rawValue,
            "code": code,
            "message": message,
            "remediation": remediation
        ]
    }

    private static func defaultMessage(permission: PermissionKind, state: PermissionState) -> String {
        switch state {
        case .granted:
            return "\(permission.rawValue) permission is available."
        case .notDetermined:
            return "\(permission.rawValue) permission has not been requested."
        case .denied:
            return "\(permission.rawValue) permission is denied."
        case .restricted:
            return "\(permission.rawValue) permission is restricted by system policy."
        case .unknown:
            return "\(permission.rawValue) permission status is unknown."
        }
    }

    private static func defaultRemediation(permission: PermissionKind, state: PermissionState) -> String {
        switch state {
        case .granted:
            return "No action is required."
        case .notDetermined:
            return "Request \(permission.rawValue) permission before enabling dependent features."
        case .denied:
            return "Open System Settings and grant \(permission.rawValue) permission to CmdTab."
        case .restricted:
            return "Change the system policy that restricts \(permission.rawValue) permission."
        case .unknown:
            return "Recheck \(permission.rawValue) permission and report the status if it remains unknown."
        }
    }
}

public struct CLIErrorSchema: Codable, Equatable, Sendable {
    public var code: String
    public var message: String
    public var remediation: String
    public var details: [String: String]

    public init(code: String, message: String, remediation: String, details: [String: String] = [:]) {
        self.code = code
        self.message = message
        self.remediation = remediation
        self.details = details
    }

    public var dictionaryRepresentation: [String: String] {
        var dictionary = details
        dictionary["code"] = code
        dictionary["message"] = message
        dictionary["remediation"] = remediation
        return dictionary
    }
}

public struct ReleaseDiagnostics: Codable, Equatable, Sendable {
    public var appVersion: String
    public var buildNumber: String
    public var macOSVersion: String
    public var permissions: [PermissionDiagnostic]
    public var settings: SettingsStore
    public var generatedAt: Date

    public init(
        appVersion: String,
        buildNumber: String,
        macOSVersion: String,
        permissions: [PermissionDiagnostic] = [],
        settings: SettingsStore = .defaults,
        generatedAt: Date = Date()
    ) {
        self.appVersion = appVersion
        self.buildNumber = buildNumber
        self.macOSVersion = macOSVersion
        self.permissions = permissions.sorted { $0.code < $1.code }
        self.settings = settings
        self.generatedAt = generatedAt
    }

    public var blockingIssues: [PermissionDiagnostic] {
        permissions.filter(\.blocksRelease)
    }

    public var metadataIssueCodes: [String] {
        var issues: [String] = []
        if Self.isMissingMetadata(appVersion, placeholderValues: ["0.0.0", "unknown"]) {
            issues.append("release.appVersion.missing")
        }
        if Self.isMissingMetadata(buildNumber, placeholderValues: ["0", "unknown"]) {
            issues.append("release.buildNumber.missing")
        }
        if Self.isMissingMetadata(macOSVersion, placeholderValues: ["unknown"]) {
            issues.append("release.macOSVersion.missing")
        }
        return issues
    }

    private static func isMissingMetadata(_ value: String, placeholderValues: Set<String>) -> Bool {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.isEmpty || placeholderValues.contains(normalized)
    }

    public var settingsIssueCodes: [String] {
        settings.validationIssues.map { "settings.\($0.rawValue)" }.sorted()
    }

    public var settingsReadyForRegistration: Bool {
        settingsIssueCodes.isEmpty
    }

    public var permissionsReadyForRelease: Bool {
        blockingIssues.isEmpty
    }

    public var readinessBlockerCodes: [String] {
        (metadataIssueCodes + settingsIssueCodes + blockingIssues.map(\.code)).sorted()
    }

    public var isReadyForRelease: Bool {
        readinessBlockerCodes.isEmpty
    }
}

public enum CleanRoomSourceKind: String, Codable, CaseIterable, Sendable {
    case projectPlan
    case appleDocumentation
    case maintainerRequirement
    case empiricalCmdTabObservation
    case originalAuthorship
}

public struct CleanRoomSource: Codable, Equatable, Sendable {
    public var kind: CleanRoomSourceKind
    public var description: String
    public var reference: String?

    public init(kind: CleanRoomSourceKind, description: String, reference: String? = nil) {
        self.kind = kind
        self.description = description
        self.reference = reference
    }
}

public struct IPCompliance: Codable, Equatable, Sendable {
    public var contributor: String
    public var sources: [CleanRoomSource]
    public var introducedDependencies: [String]
    public var copiedExternalMaterial: Bool
    public var notes: String

    public init(
        contributor: String,
        sources: [CleanRoomSource],
        introducedDependencies: [String] = [],
        copiedExternalMaterial: Bool = false,
        notes: String = ""
    ) {
        self.contributor = contributor
        self.sources = sources
        self.introducedDependencies = introducedDependencies.sorted()
        self.copiedExternalMaterial = copiedExternalMaterial
        self.notes = notes
    }

    public var isCompliant: Bool {
        !copiedExternalMaterial && introducedDependencies.isEmpty && !sources.isEmpty
    }

    public static func cleanRoomAuthored(by contributor: String, notes: String = "") -> IPCompliance {
        IPCompliance(
            contributor: contributor,
            sources: [
                CleanRoomSource(kind: .originalAuthorship, description: "Original CmdTab implementation work")
            ],
            notes: notes
        )
    }
}
