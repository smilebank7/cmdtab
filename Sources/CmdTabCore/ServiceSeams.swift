import Foundation

public struct CmdTabKeyChord: Codable, Equatable, Hashable, Sendable {
    public var key: String
    public var modifiers: Set<String>

    public init(key: String, modifiers: Set<String>) {
        self.key = key
        self.modifiers = modifiers
    }

    public static let commandTab = CmdTabKeyChord(key: "Tab", modifiers: ["Command"])
    public static let defaultActivation = CmdTabKeyChord(key: "Space", modifiers: ["Command", "Option"])
}

public struct InputEvent: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable {
        case began
        case changed
        case ended
        case cancelled
    }

    public var chord: CmdTabKeyChord
    public var phase: Phase
    public var timestamp: Date

    public init(chord: CmdTabKeyChord, phase: Phase, timestamp: Date = Date()) {
        self.chord = chord
        self.phase = phase
        self.timestamp = timestamp
    }
}

public protocol InputService: Sendable {
    func startObserving(_ chord: CmdTabKeyChord) throws
    func stopObserving()
    func nextEvent() async throws -> InputEvent
}

public protocol PermissionService: Sendable {
    func status(for permission: PermissionKind) -> PermissionState
    func request(_ permission: PermissionKind) async -> PermissionState
    func diagnostics() -> [PermissionDiagnostic]
}

public struct WindowPreview: Codable, Equatable, Sendable {
    public var windowID: WindowModel.ID
    public var size: WindowBounds
    public var generatedAt: Date
    public var unavailableReason: String?
    public var imageData: Data?
    public var pixelWidth: Int?
    public var pixelHeight: Int?
    public var contentType: String?

    public init(
        windowID: WindowModel.ID,
        size: WindowBounds,
        generatedAt: Date = Date(),
        unavailableReason: String? = nil,
        imageData: Data? = nil,
        pixelWidth: Int? = nil,
        pixelHeight: Int? = nil,
        contentType: String? = nil
    ) {
        self.windowID = windowID
        self.size = size
        self.generatedAt = generatedAt
        self.unavailableReason = unavailableReason
        self.imageData = imageData
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
        self.contentType = contentType
    }

    public var hasImage: Bool {
        imageData?.isEmpty == false
    }
}

public protocol PreviewService: Sendable {
    func preview(for window: WindowModel) async throws -> WindowPreview
    func invalidatePreview(for windowID: WindowModel.ID)
}

public enum SwitcherPresentationState: String, Codable, Sendable {
    case hidden
    case showing
    case dismissing
}

public protocol SwitcherPresenter: Sendable {
    var state: SwitcherPresentationState { get }
    func present(windows: [WindowModel], selectedWindowID: WindowModel.ID?)
    func updateSelection(windowID: WindowModel.ID?)
    func dismiss(commitSelection: Bool)
}

public final class InMemorySwitcherPresenter: SwitcherPresenter, @unchecked Sendable {
    private let lock = NSLock()
    private var storedState: SwitcherPresentationState = .hidden
    private var storedWindows: [WindowModel] = []
    private var storedSelection: WindowModel.ID?
    private var storedCommitRequest = false

    public init() {}

    public var state: SwitcherPresentationState {
        lock.lock()
        let value = storedState
        lock.unlock()
        return value
    }

    public var windows: [WindowModel] {
        lock.lock()
        let value = storedWindows
        lock.unlock()
        return value
    }

    public var selectedWindowID: WindowModel.ID? {
        lock.lock()
        let value = storedSelection
        lock.unlock()
        return value
    }

    public var lastDismissCommittedSelection: Bool {
        lock.lock()
        let value = storedCommitRequest
        lock.unlock()
        return value
    }

    public func present(windows: [WindowModel], selectedWindowID: WindowModel.ID?) {
        lock.lock()
        storedWindows = windows
        storedSelection = selectedWindowID ?? windows.first?.id
        storedState = .showing
        storedCommitRequest = false
        lock.unlock()
    }

    public func updateSelection(windowID: WindowModel.ID?) {
        lock.lock()
        storedSelection = windowID
        lock.unlock()
    }

    public func dismiss(commitSelection: Bool) {
        lock.lock()
        storedCommitRequest = commitSelection
        storedState = .hidden
        lock.unlock()
    }
}

public protocol FocusService: Sendable {
    func focus(window: WindowModel) async throws
    func lastFocusedWindow() -> WindowModel.ID?
}

public struct CLIRequest: Codable, Equatable, Sendable {
    public var arguments: [String]
    public var environment: [String: String]

    public init(arguments: [String], environment: [String: String] = [:]) {
        self.arguments = arguments
        self.environment = environment
    }
}

public struct CLIResponse: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var exitCode: Int32
    public var payload: [String: String]
    public var error: CLIErrorSchema?

    public init(schemaVersion: Int = CLIResponse.currentSchemaVersion, exitCode: Int32, payload: [String: String] = [:], error: CLIErrorSchema? = nil) {
        self.schemaVersion = schemaVersion
        self.exitCode = exitCode
        self.payload = payload
        self.error = error
    }

    public var succeeded: Bool { exitCode == 0 && error == nil }
}

public protocol CLIService: Sendable {
    func execute(_ request: CLIRequest) async -> CLIResponse
}
