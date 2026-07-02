import Foundation

public enum WindowOrderingMode: String, Codable, CaseIterable, Sendable {
    case frontToBack
    case applicationThenTitle
}

public enum SettingsValidationIssue: String, Codable, Equatable, Sendable {
    case unsupportedActivationKey
    case unsupportedActivationModifier
    case reservedActivationChord
    case missingActivationModifier
}

public struct SettingsStore: Codable, Equatable, Sendable {
    public var activationChord: CmdTabKeyChord
    public var showPreviews: Bool
    public var includeMinimizedWindows: Bool
    public var orderingMode: WindowOrderingMode
    public var diagnosticsEnabled: Bool

    public init(
        activationChord: CmdTabKeyChord = .defaultActivation,
        showPreviews: Bool = true,
        includeMinimizedWindows: Bool = false,
        orderingMode: WindowOrderingMode = .frontToBack,
        diagnosticsEnabled: Bool = true
    ) {
        self.activationChord = activationChord
        self.showPreviews = showPreviews
        self.includeMinimizedWindows = includeMinimizedWindows
        self.orderingMode = orderingMode
        self.diagnosticsEnabled = diagnosticsEnabled
    }

    public static let defaults = SettingsStore()

    public static let supportedActivationKeys: Set<String> = ["space", "tab", "grave", "`", "escape", "esc"]
    public static let supportedActivationModifiers: Set<String> = ["command", "cmd", "option", "alt", "control", "ctrl", "shift"]

    public var validationIssues: [SettingsValidationIssue] {
        var issues: [SettingsValidationIssue] = []
        if !Self.supportedActivationKeys.contains(activationChord.key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            issues.append(.unsupportedActivationKey)
        }
        if activationChord.modifiers.isEmpty {
            issues.append(.missingActivationModifier)
        }
        let unsupportedModifier = activationChord.modifiers.contains { modifier in
            !Self.supportedActivationModifiers.contains(modifier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
        }
        if unsupportedModifier {
            issues.append(.unsupportedActivationModifier)
        }
        let normalizedModifiers = activationChord.modifiers.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        if activationChord.key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "tab" &&
            normalizedModifiers.contains(where: { $0 == "command" || $0 == "cmd" }) {
            issues.append(.reservedActivationChord)
        }
        return issues
    }

    public var isValidForRegistration: Bool {
        validationIssues.isEmpty
    }

    public static func fromEnvironment(
        _ environment: [String: String],
        fallback: SettingsStore = .defaults
    ) -> SettingsStore {
        var updates: [String: String] = [:]
        if let key = environment["CMDTAB_ACTIVATION_KEY"] {
            updates["activationKey"] = key
        }
        if let modifiers = environment["CMDTAB_ACTIVATION_MODIFIERS"] {
            updates["activationModifiers"] = modifiers
        }
        if let showPreviews = environment["CMDTAB_SHOW_PREVIEWS"] {
            updates["showPreviews"] = showPreviews
        }
        if let includeMinimized = environment["CMDTAB_INCLUDE_MINIMIZED_WINDOWS"] {
            updates["includeMinimizedWindows"] = includeMinimized
        }
        if let orderingMode = environment["CMDTAB_ORDERING_MODE"] {
            updates["orderingMode"] = orderingMode
        }

        guard !updates.isEmpty else { return fallback }
        let candidate = fallback.applying(updates)
        return candidate.isValidForRegistration ? candidate : fallback
    }

    public static func migrating(_ values: [String: String]) -> SettingsStore {
        var settings = defaults

        if let key = values["activationKey"], !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let modifiers = values["activationModifiers"]?
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            settings.activationChord = CmdTabKeyChord(key: key, modifiers: Set(modifiers ?? Array(SettingsStore.defaults.activationChord.modifiers)))
        }

        if let showPreviews = boolValue(values["showPreviews"]) {
            settings.showPreviews = showPreviews
        }

        if let includeMinimizedWindows = boolValue(values["includeMinimizedWindows"]) {
            settings.includeMinimizedWindows = includeMinimizedWindows
        }

        if let orderingMode = values["orderingMode"].flatMap(WindowOrderingMode.init(rawValue:)) {
            settings.orderingMode = orderingMode
        }

        if let diagnosticsEnabled = boolValue(values["diagnosticsEnabled"]) {
            settings.diagnosticsEnabled = diagnosticsEnabled
        }

        return settings
    }

    public func applying(_ updates: [String: String]) -> SettingsStore {
        var merged = dictionaryRepresentation
        updates.forEach { key, value in merged[key] = value }
        return SettingsStore.migrating(merged)
    }

    public var dictionaryRepresentation: [String: String] {
        [
            "activationKey": activationChord.key,
            "activationModifiers": activationChord.modifiers.sorted().joined(separator: ","),
            "showPreviews": String(showPreviews),
            "includeMinimizedWindows": String(includeMinimizedWindows),
            "orderingMode": orderingMode.rawValue,
            "diagnosticsEnabled": String(diagnosticsEnabled)
        ]
    }

    private static func boolValue(_ value: String?) -> Bool? {
        guard let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return nil
        }

        switch normalized {
        case "1", "true", "yes", "on":
            return true
        case "0", "false", "no", "off":
            return false
        default:
            return nil
        }
    }
}
