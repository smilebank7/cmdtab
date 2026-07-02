#if canImport(AppKit) && canImport(CoreGraphics)
import AppKit
import CoreGraphics
import Foundation

public struct MacApplicationSnapshot: Equatable, Sendable {
    public var processIdentifier: Int32
    public var localizedName: String?
    public var bundleIdentifier: String?
    public var iconData: Data?
    public var isHidden: Bool
    public var isTerminated: Bool

    public init(
        processIdentifier: Int32,
        localizedName: String? = nil,
        bundleIdentifier: String? = nil,
        iconData: Data? = nil,
        isHidden: Bool = false,
        isTerminated: Bool = false
    ) {
        self.processIdentifier = processIdentifier
        self.localizedName = localizedName
        self.bundleIdentifier = bundleIdentifier
        self.iconData = iconData
        self.isHidden = isHidden
        self.isTerminated = isTerminated
    }
}

public struct MacScreenSnapshot: Equatable, Sendable {
    public var identifier: String?
    public var localizedName: String?
    public var frame: WindowBounds

    public init(identifier: String? = nil, localizedName: String? = nil, frame: WindowBounds) {
        self.identifier = identifier
        self.localizedName = localizedName
        self.frame = frame
    }
}

public struct MacWindowSnapshot: Equatable, Sendable {
    public var windowID: WindowModel.ID
    public var ownerPID: Int32
    public var ownerName: String
    public var windowTitle: String
    public var bounds: WindowBounds
    public var layer: Int
    public var alpha: Double
    public var isOnScreen: Bool
    public var sharingState: Int?

    public init(
        windowID: WindowModel.ID,
        ownerPID: Int32,
        ownerName: String,
        windowTitle: String = "",
        bounds: WindowBounds,
        layer: Int = 0,
        alpha: Double = 1,
        isOnScreen: Bool = true,
        sharingState: Int? = nil
    ) {
        self.windowID = windowID
        self.ownerPID = ownerPID
        self.ownerName = ownerName
        self.windowTitle = windowTitle
        self.bounds = bounds
        self.layer = layer
        self.alpha = alpha
        self.isOnScreen = isOnScreen
        self.sharingState = sharingState
    }

    public init?(dictionary: [String: Any]) {
        guard
            let windowID = Self.uint64Value(dictionary[kCGWindowNumber as String]),
            let ownerPID = Self.int32Value(dictionary[kCGWindowOwnerPID as String]),
            let ownerName = Self.stringValue(dictionary[kCGWindowOwnerName as String]),
            let bounds = Self.boundsValue(dictionary[kCGWindowBounds as String])
        else {
            return nil
        }

        self.init(
            windowID: windowID,
            ownerPID: ownerPID,
            ownerName: ownerName,
            windowTitle: Self.stringValue(dictionary[kCGWindowName as String]) ?? "",
            bounds: bounds,
            layer: Self.intValue(dictionary[kCGWindowLayer as String]) ?? 0,
            alpha: Self.doubleValue(dictionary[kCGWindowAlpha as String]) ?? 1,
            isOnScreen: Self.boolValue(dictionary[kCGWindowIsOnscreen as String]) ?? false,
            sharingState: Self.intValue(dictionary[kCGWindowSharingState as String])
        )
    }

    private static func stringValue(_ value: Any?) -> String? {
        value as? String
    }

    private static func boolValue(_ value: Any?) -> Bool? {
        if let value = value as? Bool { return value }
        if let value = value as? NSNumber { return value.boolValue }
        return nil
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let value = value as? Int { return value }
        if let value = value as? NSNumber { return value.intValue }
        return nil
    }

    private static func int32Value(_ value: Any?) -> Int32? {
        guard let intValue = intValue(value), intValue >= Int(Int32.min), intValue <= Int(Int32.max) else { return nil }
        return Int32(intValue)
    }

    private static func uint64Value(_ value: Any?) -> UInt64? {
        if let value = value as? UInt64 { return value }
        if let value = value as? UInt32 { return UInt64(value) }
        if let value = value as? Int, value >= 0 { return UInt64(value) }
        if let value = value as? NSNumber {
            let signedValue = value.int64Value
            return signedValue >= 0 ? UInt64(signedValue) : nil
        }
        return nil
    }

    private static func doubleValue(_ value: Any?) -> Double? {
        if let value = value as? Double { return value }
        if let value = value as? CGFloat { return Double(value) }
        if let value = value as? NSNumber { return value.doubleValue }
        return nil
    }

    private static func boundsValue(_ value: Any?) -> WindowBounds? {
        if let bounds = value as? WindowBounds {
            return bounds
        }
        if let rect = value as? CGRect {
            return WindowBounds(x: Double(rect.origin.x), y: Double(rect.origin.y), width: Double(rect.width), height: Double(rect.height))
        }
        guard let dictionary = value as? [String: Any] else {
            return nil
        }
        guard
            let x = doubleValue(dictionary["X"] ?? dictionary["x"]),
            let y = doubleValue(dictionary["Y"] ?? dictionary["y"]),
            let width = doubleValue(dictionary["Width"] ?? dictionary["width"]),
            let height = doubleValue(dictionary["Height"] ?? dictionary["height"])
        else {
            return nil
        }
        return WindowBounds(x: x, y: y, width: width, height: height)
    }
}

public struct MacWindowModelMapper: Sendable {
    public var ignoredBundleIdentifiers: Set<String>
    public var ignoredApplicationNames: Set<String>
    public var minimumWindowArea: Double

    public init(
        ignoredBundleIdentifiers: Set<String> = [],
        ignoredApplicationNames: Set<String> = [],
        minimumWindowArea: Double = 1
    ) {
        self.ignoredBundleIdentifiers = ignoredBundleIdentifiers
        self.ignoredApplicationNames = ignoredApplicationNames
        self.minimumWindowArea = minimumWindowArea
    }

    public func map(
        snapshots: [MacWindowSnapshot],
        applications: [Int32: MacApplicationSnapshot] = [:],
        screens: [MacScreenSnapshot] = []
    ) -> [WindowModel] {
        snapshots.enumerated().map { offset, snapshot in
            map(snapshot: snapshot, orderIndex: offset, application: applications[snapshot.ownerPID], screens: screens)
        }
    }

    public func mapDictionaries(
        _ dictionaries: [[String: Any]],
        applications: [Int32: MacApplicationSnapshot] = [:],
        screens: [MacScreenSnapshot] = []
    ) -> [WindowModel] {
        map(snapshots: dictionaries.compactMap(MacWindowSnapshot.init(dictionary:)), applications: applications, screens: screens)
    }

    public func orderedModels(
        snapshots: [MacWindowSnapshot],
        applications: [Int32: MacApplicationSnapshot] = [:],
        screens: [MacScreenSnapshot] = [],
        includeMinimized: Bool = false,
        orderingMode: WindowOrderingMode = .frontToBack
    ) -> [WindowModel] {
        WindowModel.orderedForSwitching(
            map(snapshots: snapshots, applications: applications, screens: screens),
            includeMinimized: includeMinimized,
            orderingMode: orderingMode
        )
    }

    private func map(
        snapshot: MacWindowSnapshot,
        orderIndex: Int,
        application: MacApplicationSnapshot?,
        screens: [MacScreenSnapshot]
    ) -> WindowModel {
        let bundleIdentifier = application?.bundleIdentifier
        let applicationName = trimmed(application?.localizedName).isEmpty ? trimmed(snapshot.ownerName) : trimmed(application?.localizedName)
        let title = trimmed(snapshot.windowTitle)
        let screen = screenMetadata(for: snapshot.bounds, screens: screens)
        let isIgnored = shouldIgnore(snapshot: snapshot, applicationName: applicationName, bundleIdentifier: bundleIdentifier)
        let isVisible = snapshot.alpha > 0 && !(application?.isHidden ?? false) && !(application?.isTerminated ?? false)
        let isOnScreen = snapshot.isOnScreen && (screens.isEmpty || screen != nil)
        let area = snapshot.bounds.width * snapshot.bounds.height
        var reasons: [WindowEligibilityReason] = []

        if snapshot.layer != 0 || area < minimumWindowArea {
            reasons.append(.ignored)
        }

        return WindowModel(
            id: snapshot.windowID,
            title: title,
            applicationName: applicationName,
            bundleIdentifier: bundleIdentifier,
            applicationIconData: application?.iconData,
            processIdentifier: snapshot.ownerPID,
            bounds: snapshot.bounds,
            orderIndex: orderIndex,
            isMinimized: false,
            isVisible: isVisible,
            shouldIgnore: isIgnored,
            isOnScreen: isOnScreen,
            screen: screen,
            eligibilityReasons: reasons
        )
    }

    private func shouldIgnore(snapshot: MacWindowSnapshot, applicationName: String, bundleIdentifier: String?) -> Bool {
        if snapshot.layer != 0 || snapshot.alpha <= 0 {
            return true
        }
        if let bundleIdentifier, ignoredBundleIdentifiers.contains(bundleIdentifier) {
            return true
        }
        if ignoredApplicationNames.contains(applicationName) {
            return true
        }
        return false
    }

    private func screenMetadata(for bounds: WindowBounds, screens: [MacScreenSnapshot]) -> WindowScreenMetadata? {
        guard let screen = screens.max(by: { intersectionArea(bounds, $0.frame) < intersectionArea(bounds, $1.frame) }) else {
            return nil
        }
        guard intersectionArea(bounds, screen.frame) > 0 else {
            return nil
        }
        return WindowScreenMetadata(identifier: screen.identifier, localizedName: screen.localizedName, frame: screen.frame)
    }

    private func intersectionArea(_ lhs: WindowBounds, _ rhs: WindowBounds) -> Double {
        let minX = max(lhs.x, rhs.x)
        let minY = max(lhs.y, rhs.y)
        let maxX = min(lhs.x + lhs.width, rhs.x + rhs.width)
        let maxY = min(lhs.y + lhs.height, rhs.y + rhs.height)
        return max(0, maxX - minX) * max(0, maxY - minY)
    }

    private func trimmed(_ value: String?) -> String {
        value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}

public struct MacWindowModelProvider: Sendable {
    public var mapper: MacWindowModelMapper

    public init(mapper: MacWindowModelMapper = MacWindowModelMapper()) {
        self.mapper = mapper
    }

    public func windows() -> [WindowModel] {
        mapper.map(snapshots: windowSnapshots(), applications: applicationSnapshots(), screens: screenSnapshots())
    }

    public func orderedWindows(
        includeMinimized: Bool = false,
        orderingMode: WindowOrderingMode = .frontToBack
    ) -> [WindowModel] {
        WindowModel.orderedForSwitching(windows(), includeMinimized: includeMinimized, orderingMode: orderingMode)
    }

    public func screenRecordingState() -> PermissionState {
        CGPreflightScreenCaptureAccess() ? .granted : .notDetermined
    }

    private func windowSnapshots() -> [MacWindowSnapshot] {
        guard let rawWindows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        return rawWindows.compactMap(MacWindowSnapshot.init(dictionary:))
    }

    private func applicationSnapshots() -> [Int32: MacApplicationSnapshot] {
        Dictionary(
            NSWorkspace.shared.runningApplications.map { application in
                (
                    application.processIdentifier,
                    MacApplicationSnapshot(
                        processIdentifier: application.processIdentifier,
                        localizedName: application.localizedName,
                        bundleIdentifier: application.bundleIdentifier,
                        iconData: iconPNGData(for: application),
                        isHidden: application.isHidden,
                        isTerminated: application.isTerminated
                    )
                )
            },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private func iconPNGData(for application: NSRunningApplication) -> Data? {
        guard let tiffData = application.icon?.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData) else {
            return nil
        }
        return bitmap.representation(using: .png, properties: [:])
    }

    private func screenSnapshots() -> [MacScreenSnapshot] {
        NSScreen.screens.map { screen in
            MacScreenSnapshot(
                identifier: screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")].map { String(describing: $0) },
                localizedName: screen.localizedName,
                frame: WindowBounds(
                    x: Double(screen.frame.origin.x),
                    y: Double(screen.frame.origin.y),
                    width: Double(screen.frame.width),
                    height: Double(screen.frame.height)
                )
            )
        }
    }
}
#endif
