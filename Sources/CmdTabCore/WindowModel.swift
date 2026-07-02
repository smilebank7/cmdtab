import Foundation

public struct WindowBounds: Codable, Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var hasPositiveArea: Bool {
        width > 0 && height > 0
    }
}
public enum WindowEligibilityReason: String, Codable, CaseIterable, Hashable, Sendable {
    case hidden
    case minimized
    case ignored
    case emptyBounds
    case offScreen
    case stale
}

public struct WindowScreenMetadata: Codable, Equatable, Hashable, Sendable {
    public var identifier: String?
    public var localizedName: String?
    public var frame: WindowBounds?

    public init(identifier: String? = nil, localizedName: String? = nil, frame: WindowBounds? = nil) {
        self.identifier = identifier
        self.localizedName = localizedName
        self.frame = frame
    }
}


public struct WindowModel: Identifiable, Codable, Equatable, Hashable, Sendable {
    public typealias ID = UInt64

    public var id: ID
    public var title: String
    public var applicationName: String
    public var bundleIdentifier: String?
    public var applicationIconData: Data?
    public var processIdentifier: Int32
    public var bounds: WindowBounds
    public var orderIndex: Int
    public var isMinimized: Bool
    public var isVisible: Bool
    public var shouldIgnore: Bool

    public var isOnScreen: Bool
    public var screen: WindowScreenMetadata?
    public var isStale: Bool
    public var eligibilityReasons: [WindowEligibilityReason]
    public init(
        id: ID,
        title: String,
        applicationName: String,
        bundleIdentifier: String? = nil,
        applicationIconData: Data? = nil,
        processIdentifier: Int32,
        bounds: WindowBounds,
        orderIndex: Int,
        isMinimized: Bool = false,
        isVisible: Bool = true,
        shouldIgnore: Bool = false,
        isOnScreen: Bool = true,
        screen: WindowScreenMetadata? = nil,
        isStale: Bool = false,
        eligibilityReasons: [WindowEligibilityReason] = []
    ) {
        self.id = id
        self.title = title
        self.applicationName = applicationName
        self.bundleIdentifier = bundleIdentifier
        self.applicationIconData = applicationIconData
        self.processIdentifier = processIdentifier
        self.bounds = bounds
        self.orderIndex = orderIndex
        self.isMinimized = isMinimized
        self.isVisible = isVisible
        self.shouldIgnore = shouldIgnore
        self.isOnScreen = isOnScreen
        self.screen = screen
        self.isStale = isStale
        self.eligibilityReasons = eligibilityReasons
    }

    public var isEligibleForSwitching: Bool {
        isEligibleForSwitching(includeMinimized: false)
    }

    public func ineligibilityReasons(includeMinimized: Bool = false) -> [WindowEligibilityReason] {
        var reasons = eligibilityReasons
        if !isVisible {
            reasons.append(.hidden)
        }
        if isMinimized && !includeMinimized {
            reasons.append(.minimized)
        }
        if shouldIgnore {
            reasons.append(.ignored)
        }
        if !bounds.hasPositiveArea {
            reasons.append(.emptyBounds)
        }
        if !isOnScreen {
            reasons.append(.offScreen)
        }
        if isStale {
            reasons.append(.stale)
        }
        return uniqueReasons(reasons)
    }

    private func uniqueReasons(_ reasons: [WindowEligibilityReason]) -> [WindowEligibilityReason] {
        var seen: Set<WindowEligibilityReason> = []
        return reasons.filter { reason in
            seen.insert(reason).inserted
        }
    }

    public func isEligibleForSwitching(includeMinimized: Bool) -> Bool {
        ineligibilityReasons(includeMinimized: includeMinimized).isEmpty
    }

    public static func filterEligible(_ windows: [WindowModel], includeMinimized: Bool = false) -> [WindowModel] {
        windows.filter { $0.isEligibleForSwitching(includeMinimized: includeMinimized) }
    }

    public static func filterEligibilityReasons(
        _ windows: [WindowModel],
        includeMinimized: Bool = false
    ) -> [WindowModel.ID: [WindowEligibilityReason]] {
        Dictionary(
            windows.map { window in
                (window.id, window.ineligibilityReasons(includeMinimized: includeMinimized))
            },
            uniquingKeysWith: { first, _ in first }
        )
    }

    public static func removingStale(_ windows: [WindowModel], retainingIDs currentIDs: Set<WindowModel.ID>) -> [WindowModel] {
        windows.filter { currentIDs.contains($0.id) }
    }

    public static func staleWindows(_ windows: [WindowModel], retainingIDs currentIDs: Set<WindowModel.ID>) -> [WindowModel] {
        windows.filter { !currentIDs.contains($0.id) }
    }

    public static func currentIDs(in windows: [WindowModel]) -> Set<WindowModel.ID> {
        Set(windows.map(\.id))
    }

    public static func orderedForSwitching(
        _ windows: [WindowModel],
        includeMinimized: Bool = false,
        orderingMode: WindowOrderingMode = .frontToBack
    ) -> [WindowModel] {
        filterEligible(windows, includeMinimized: includeMinimized).sorted { lhs, rhs in
            comparisonKey(for: lhs, orderingMode: orderingMode).lexicographicallyPrecedes(comparisonKey(for: rhs, orderingMode: orderingMode))
        }
    }

    private static func comparisonKey(for window: WindowModel, orderingMode: WindowOrderingMode) -> [String] {
        switch orderingMode {
        case .frontToBack:
            return [
                padded(window.orderIndex),
                normalized(window.applicationName),
                normalized(window.title),
                padded(Int(window.processIdentifier)),
                padded(window.id)
            ]
        case .applicationThenTitle:
            return [
                normalized(window.applicationName),
                normalized(window.title),
                padded(window.orderIndex),
                padded(Int(window.processIdentifier)),
                padded(window.id)
            ]
        }
    }

    private static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func padded(_ value: Int) -> String {
        String(format: "%020d", value)
    }

    private static func padded(_ value: UInt64) -> String {
        String(format: "%020llu", value)
    }
}
