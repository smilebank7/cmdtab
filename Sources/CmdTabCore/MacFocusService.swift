#if canImport(AppKit) && canImport(ApplicationServices)
import AppKit
import ApplicationServices
import Foundation

public final class MacFocusService: FocusService, @unchecked Sendable {
    private let permissionService: PermissionService
    private var lastFocused: WindowModel.ID?

    public init(permissionService: PermissionService = MacPermissionService()) {
        self.permissionService = permissionService
    }

    public func focus(window: WindowModel) async throws {
        guard permissionService.status(for: .accessibility).allowsFeatureUse else {
            throw FocusFailure.accessibilityDenied()
        }
        guard let app = NSRunningApplication(processIdentifier: window.processIdentifier), !app.isTerminated else {
            throw FocusFailure.appProcessUnavailable(pid: window.processIdentifier)
        }

        app.unhide()
        app.activate(options: [.activateAllWindows])

        let appElement = AXUIElementCreateApplication(window.processIdentifier)
        let candidates = try copyWindows(from: appElement)
        let target = try bestMatch(for: window, in: candidates)

        let focusStatus = AXUIElementSetAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, target)
        guard focusStatus == .success else {
            throw FocusFailure.focusRefused(title: window.title)
        }
        let raiseStatus = AXUIElementPerformAction(target, kAXRaiseAction as CFString)
        guard raiseStatus == .success else {
            throw FocusFailure.focusRefused(title: window.title)
        }
        lastFocused = window.id
    }

    public func lastFocusedWindow() -> WindowModel.ID? {
        lastFocused
    }

    private func copyWindows(from appElement: AXUIElement) throws -> [AXUIElement] {
        var rawValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &rawValue)
        guard status == .success else {
            throw FocusFailure.focusRefused(title: "AX windows unavailable")
        }
        guard let windows = rawValue as? [AXUIElement], !windows.isEmpty else { return [] }
        return windows
    }

    private func bestMatch(for window: WindowModel, in elements: [AXUIElement]) throws -> AXUIElement {
        let candidates = elements.map { element in
            FocusWindowCandidate(title: title(of: element), bounds: bounds(of: element))
        }

        switch FocusWindowMatcher.bestMatch(for: window, candidates: candidates) {
        case .matched(let index):
            return elements[index]
        case .notFound:
            throw FocusFailure.windowNotFound(title: window.title)
        case .ambiguous:
            throw FocusFailure.unsupportedWindow(title: window.title)
        }
    }

    private func title(of element: AXUIElement) -> String? {
        var rawValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &rawValue)
        guard status == .success else { return nil }
        return rawValue as? String
    }

    private func bounds(of element: AXUIElement) -> WindowBounds? {
        guard let position = pointAttribute(kAXPositionAttribute, of: element),
              let size = sizeAttribute(kAXSizeAttribute, of: element) else {
            return nil
        }
        return WindowBounds(x: position.x, y: position.y, width: size.width, height: size.height)
    }

    private func pointAttribute(_ attribute: String, of element: AXUIElement) -> CGPoint? {
        var rawValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &rawValue)
        guard status == .success,
              let rawValue,
              CFGetTypeID(rawValue) == AXValueGetTypeID() else {
            return nil
        }
        let value = rawValue as! AXValue
        guard AXValueGetType(value) == .cgPoint else { return nil }
        var point = CGPoint.zero
        guard AXValueGetValue(value, .cgPoint, &point) else { return nil }
        return point
    }

    private func sizeAttribute(_ attribute: String, of element: AXUIElement) -> CGSize? {
        var rawValue: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, attribute as CFString, &rawValue)
        guard status == .success,
              let rawValue,
              CFGetTypeID(rawValue) == AXValueGetTypeID() else {
            return nil
        }
        let value = rawValue as! AXValue
        guard AXValueGetType(value) == .cgSize else { return nil }
        var size = CGSize.zero
        guard AXValueGetValue(value, .cgSize, &size) else { return nil }
        return size
    }
}

struct FocusWindowCandidate: Equatable, Sendable {
    var title: String?
    var bounds: WindowBounds?

    init(title: String?, bounds: WindowBounds?) {
        self.title = title
        self.bounds = bounds
    }
}

enum FocusWindowMatch: Equatable, Sendable {
    case matched(Int)
    case notFound
    case ambiguous
}

enum FocusWindowMatcher {
    static func bestMatch(for window: WindowModel, candidates: [FocusWindowCandidate]) -> FocusWindowMatch {
        let requestedTitle = normalized(window.title)
        if requestedTitle.isEmpty {
            return uniqueBoundsMatch(for: window, indices: candidates.indices, candidates: candidates)
        }

        let titleMatches = candidates.indices.filter { normalized(candidates[$0].title ?? "") == requestedTitle }
        guard !titleMatches.isEmpty else { return .notFound }

        let boundsMatch = uniqueBoundsMatch(for: window, indices: titleMatches, candidates: candidates)
        switch boundsMatch {
        case .matched, .ambiguous:
            return boundsMatch
        case .notFound:
            return titleMatches.count == 1 ? .matched(titleMatches[0]) : .ambiguous
        }
    }

    private static func uniqueBoundsMatch(
        for window: WindowModel,
        indices: Range<Array<FocusWindowCandidate>.Index>,
        candidates: [FocusWindowCandidate]
    ) -> FocusWindowMatch {
        uniqueBoundsMatch(for: window, indices: Array(indices), candidates: candidates)
    }

    private static func uniqueBoundsMatch(
        for window: WindowModel,
        indices: [Array<FocusWindowCandidate>.Index],
        candidates: [FocusWindowCandidate]
    ) -> FocusWindowMatch {
        let matches = indices.filter { index in
            guard let bounds = candidates[index].bounds else { return false }
            return approximatelyEqual(bounds, window.bounds)
        }
        if matches.count == 1 {
            return .matched(matches[0])
        }
        return matches.isEmpty ? .notFound : .ambiguous
    }

    private static func approximatelyEqual(_ lhs: WindowBounds, _ rhs: WindowBounds) -> Bool {
        abs(lhs.x - rhs.x) <= 2 &&
            abs(lhs.y - rhs.y) <= 2 &&
            abs(lhs.width - rhs.width) <= 2 &&
            abs(lhs.height - rhs.height) <= 2
    }

    private static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
#endif
