#if canImport(AppKit) && canImport(ScreenCaptureKit)
import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

public final class ScreenCapturePreviewService: PreviewService, @unchecked Sendable {
    public typealias CapturePreview = @Sendable (_ window: WindowModel, _ maximumPixelDimension: Int) async throws -> WindowPreview

    private let permissionService: PermissionService
    private let maximumPixelDimension: Int
    private let capturePreview: CapturePreview
    private let cacheLock = NSLock()
    private var cache: [WindowModel.ID: WindowPreview] = [:]

    public convenience init(
        permissionService: PermissionService = MacPermissionService(),
        maximumPixelDimension: Int = 360
    ) {
        self.init(
            permissionService: permissionService,
            maximumPixelDimension: maximumPixelDimension,
            capturePreview: { window, maximumPixelDimension in
                try await ScreenCapturePreviewService.livePreview(
                    for: window,
                    maximumPixelDimension: maximumPixelDimension
                )
            }
        )
    }

    public init(
        permissionService: PermissionService,
        maximumPixelDimension: Int = 360,
        capturePreview: @escaping CapturePreview
    ) {
        self.permissionService = permissionService
        self.maximumPixelDimension = max(1, maximumPixelDimension)
        self.capturePreview = capturePreview
    }

    public func preview(for window: WindowModel) async throws -> WindowPreview {
        guard permissionService.status(for: .screenRecording).allowsFeatureUse else {
            invalidatePreview(for: window.id)
            return WindowPreview(
                windowID: window.id,
                size: window.bounds,
                unavailableReason: "Screen Recording permission is required for window thumbnails."
            )
        }

        if let cached = cachedPreview(for: window.id) {
            return cached
        }

        do {
            let preview = try await capturePreview(window, maximumPixelDimension)
            if preview.hasImage {
                store(preview)
            }
            return preview
        } catch {
            return WindowPreview(
                windowID: window.id,
                size: window.bounds,
                unavailableReason: "Window thumbnail capture failed: \(error.localizedDescription)"
            )
        }
    }

    public func invalidatePreview(for windowID: WindowModel.ID) {
        cacheLock.lock()
        cache[windowID] = nil
        cacheLock.unlock()
    }

    private func cachedPreview(for windowID: WindowModel.ID) -> WindowPreview? {
        cacheLock.lock()
        let preview = cache[windowID]
        cacheLock.unlock()
        return preview
    }

    private func store(_ preview: WindowPreview) {
        cacheLock.lock()
        cache[preview.windowID] = preview
        cacheLock.unlock()
    }

    private static func livePreview(for window: WindowModel, maximumPixelDimension: Int) async throws -> WindowPreview {
        let content = try await SCShareableContent.current
        guard let shareableWindow = content.windows.first(where: { UInt64($0.windowID) == window.id }) else {
            return WindowPreview(
                windowID: window.id,
                size: window.bounds,
                unavailableReason: "The selected window is no longer available for capture."
            )
        }

        let image = try await captureImage(
            for: shareableWindow,
            bounds: window.bounds,
            maximumPixelDimension: maximumPixelDimension
        )
        guard let pngData = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
            return WindowPreview(
                windowID: window.id,
                size: window.bounds,
                unavailableReason: "The captured thumbnail could not be encoded."
            )
        }

        return WindowPreview(
            windowID: window.id,
            size: window.bounds,
            imageData: pngData,
            pixelWidth: image.width,
            pixelHeight: image.height,
            contentType: "image/png"
        )
    }

    private static func captureImage(
        for window: SCWindow,
        bounds: WindowBounds,
        maximumPixelDimension: Int
    ) async throws -> CGImage {
        let configuration = SCStreamConfiguration()
        let targetSize = thumbnailSize(for: bounds, maximumPixelDimension: maximumPixelDimension)
        configuration.width = targetSize.width
        configuration.height = targetSize.height
        configuration.showsCursor = false
        configuration.capturesAudio = false

        let filter = SCContentFilter(desktopIndependentWindow: window)
        return try await withCheckedThrowingContinuation { continuation in
            SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) { image, error in
                if let image {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
                }
            }
        }
    }

    private static func thumbnailSize(
        for bounds: WindowBounds,
        maximumPixelDimension: Int
    ) -> (width: Int, height: Int) {
        let width = max(1.0, bounds.width)
        let height = max(1.0, bounds.height)
        let scale = min(Double(maximumPixelDimension) / max(width, height), 1.0)
        return (
            width: max(1, Int((width * scale).rounded())),
            height: max(1, Int((height * scale).rounded()))
        )
    }
}
#endif
