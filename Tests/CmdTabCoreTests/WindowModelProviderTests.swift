import Foundation
import XCTest
import CoreGraphics
@testable import CmdTabCore

final class WindowModelProviderTests: XCTestCase {
    func testMapperCombinesWindowSnapshotsWithApplicationMetadata() {
        let mapper = MacWindowModelMapper()
        let screen = MacScreenSnapshot(
            identifier: "built-in",
            localizedName: "Built-in Display",
            frame: WindowBounds(x: 0, y: 0, width: 1440, height: 900)
        )
        let snapshots = [
            MacWindowSnapshot(
                windowID: 101,
                ownerPID: 501,
                ownerName: "Finder",
                windowTitle: "Desktop",
                bounds: WindowBounds(x: 20, y: 30, width: 640, height: 480)
            ),
            MacWindowSnapshot(
                windowID: 102,
                ownerPID: 502,
                ownerName: "Browser",
                windowTitle: "Research",
                bounds: WindowBounds(x: 50, y: 80, width: 900, height: 600)
            ),
        ]
        let applications: [Int32: MacApplicationSnapshot] = [
            501: MacApplicationSnapshot(
                processIdentifier: 501,
                localizedName: "Finder",
                bundleIdentifier: "com.apple.finder"
            ),
            502: MacApplicationSnapshot(
                processIdentifier: 502,
                localizedName: "CmdTab Test Browser",
                bundleIdentifier: "dev.cmdtab.browser-fixture",
                iconData: Data([1, 2, 3]),
            ),
        ]

        let models = mapper.map(snapshots: snapshots, applications: applications, screens: [screen])

        XCTAssertEqual(models.map(\.id), [101, 102])
        XCTAssertEqual(models.map(\.orderIndex), [0, 1])
        XCTAssertEqual(models[0].applicationName, "Finder")
        XCTAssertEqual(models[0].title, "Desktop")
        XCTAssertEqual(models[0].bundleIdentifier, "com.apple.finder")
        XCTAssertEqual(models[0].screen, WindowScreenMetadata(identifier: "built-in", localizedName: "Built-in Display", frame: screen.frame))
        XCTAssertEqual(models[1].applicationName, "CmdTab Test Browser")
        XCTAssertEqual(models[1].title, "Research")
        XCTAssertEqual(models[1].bundleIdentifier, "dev.cmdtab.browser-fixture")
        XCTAssertEqual(models[1].applicationIconData, Data([1, 2, 3]))
    }

    func testMapperUsesWindowOwnerWhenApplicationSnapshotIsMissing() {
        let mapper = MacWindowModelMapper()
        let snapshots = [
            MacWindowSnapshot(
                windowID: 201,
                ownerPID: 601,
                ownerName: "Preview",
                windowTitle: "Clean Room Fixture.pdf",
                bounds: WindowBounds(x: 10, y: 20, width: 500, height: 400)
            ),
        ]

        let models = mapper.map(snapshots: snapshots, applications: [:])

        XCTAssertEqual(models.count, 1)
        XCTAssertEqual(models[0].applicationName, "Preview")
        XCTAssertEqual(models[0].bundleIdentifier, nil)
        XCTAssertEqual(models[0].processIdentifier, 601)
        XCTAssertEqual(models[0].ineligibilityReasons(), [])
        XCTAssertTrue(models[0].isEligibleForSwitching)
    }

    func testMapperMarksHiddenAndIgnoredWindowsIneligibleWithoutDroppingSnapshots() {
        let mapper = MacWindowModelMapper(ignoredApplicationNames: ["Beta Calendar"])
        let snapshots = [
            MacWindowSnapshot(
                windowID: 301,
                ownerPID: 701,
                ownerName: "Alpha Notes",
                windowTitle: "Hidden Note",
                bounds: WindowBounds(x: 0, y: 0, width: 300, height: 300)
            ),
            MacWindowSnapshot(
                windowID: 302,
                ownerPID: 702,
                ownerName: "Beta Calendar",
                windowTitle: "Menu Extra",
                bounds: WindowBounds(x: 0, y: 0, width: 300, height: 300)
            ),
        ]
        let applications: [Int32: MacApplicationSnapshot] = [
            701: MacApplicationSnapshot(processIdentifier: 701, localizedName: "Alpha Notes", isHidden: true),
            702: MacApplicationSnapshot(processIdentifier: 702, localizedName: "Beta Calendar", isHidden: false),
        ]

        let models = mapper.map(snapshots: snapshots, applications: applications)

        XCTAssertEqual(models.map(\.id), [301, 302])
        XCTAssertFalse(models[0].isVisible)
        XCTAssertEqual(models[0].ineligibilityReasons(), [.hidden])
        XCTAssertTrue(models[1].shouldIgnore)
        XCTAssertEqual(models[1].ineligibilityReasons(), [.ignored])
        XCTAssertEqual(WindowModel.filterEligible(models), [])
    }

    func testMapperPreservesSnapshotVisibilityAndScreenMetadataForOffScreenWindows() {
        let mapper = MacWindowModelMapper()
        let screen = MacScreenSnapshot(
            identifier: "primary",
            localizedName: "Studio Display",
            frame: WindowBounds(x: 0, y: 0, width: 1440, height: 900)
        )
        let snapshots = [
            MacWindowSnapshot(
                windowID: 401,
                ownerPID: 801,
                ownerName: "Mail Fixture",
                windowTitle: "Inbox",
                bounds: WindowBounds(x: 100, y: 100, width: 600, height: 500),
                isOnScreen: true
            ),
            MacWindowSnapshot(
                windowID: 402,
                ownerPID: 802,
                ownerName: "Mail Fixture",
                windowTitle: "Detached Composer",
                bounds: WindowBounds(x: 4000, y: 100, width: 600, height: 500),
                isOnScreen: false
            ),
        ]

        let models = mapper.map(snapshots: snapshots, applications: [:], screens: [screen])

        XCTAssertTrue(models[0].isOnScreen)
        XCTAssertEqual(models[0].screen, WindowScreenMetadata(identifier: "primary", localizedName: "Studio Display", frame: screen.frame))
        XCTAssertEqual(models[0].ineligibilityReasons(), [])
        XCTAssertFalse(models[1].isOnScreen)
        XCTAssertNil(models[1].screen)
        XCTAssertEqual(models[1].ineligibilityReasons(), [.offScreen])
        XCTAssertEqual(WindowModel.filterEligible(models).map(\.id), [401])
    }

    func testWindowEligibilityReasonsAreStableUniqueAndRespectIncludeMinimized() {
        let window = WindowModel(
            id: 501,
            title: "Ignored Fixture",
            applicationName: "Alpha Browser",
            processIdentifier: 901,
            bounds: WindowBounds(x: 10, y: 10, width: 0, height: 200),
            orderIndex: 0,
            isMinimized: true,
            isVisible: false,
            shouldIgnore: true,
            isOnScreen: false,
            isStale: true,
            eligibilityReasons: [.ignored, .hidden]
        )

        XCTAssertEqual(window.ineligibilityReasons(), [
            .ignored,
            .hidden,
            .minimized,
            .emptyBounds,
            .offScreen,
            .stale,
        ])
        XCTAssertEqual(window.ineligibilityReasons(includeMinimized: true), [
            .ignored,
            .hidden,
            .emptyBounds,
            .offScreen,
            .stale,
        ])
        XCTAssertFalse(window.isEligibleForSwitching)
        XCTAssertFalse(window.isEligibleForSwitching(includeMinimized: true))
    }

    func testFilterEligibilityReasonsReportsReasonsByWindowID() {
        let eligible = makeWindow(id: 601, title: "Visible", applicationName: "Files")
        let minimized = makeWindow(id: 602, title: "Minimized", applicationName: "Files", isMinimized: true)
        let offScreen = makeWindow(id: 603, title: "Off Screen", applicationName: "Files", isOnScreen: false)

        let reasons = WindowModel.filterEligibilityReasons([eligible, minimized, offScreen])

        XCTAssertEqual(reasons[601], [])
        XCTAssertEqual(reasons[602], [.minimized])
        XCTAssertEqual(reasons[603], [.offScreen])
        XCTAssertEqual(WindowModel.filterEligible([eligible, minimized, offScreen]).map(\.id), [601])
        XCTAssertEqual(WindowModel.filterEligible([eligible, minimized, offScreen], includeMinimized: true).map(\.id), [601, 602])
    }

    func testRemovingStaleDropsMissingSnapshotIDsAndReportsStaleWindows() {
        let currentFront = makeWindow(id: 701, title: "Front", applicationName: "Mail Fixture", orderIndex: 0)
        let staleMiddle = makeWindow(id: 702, title: "Closed", applicationName: "Calendar Fixture", orderIndex: 1)
        let currentBack = makeWindow(id: 703, title: "Back", applicationName: "Notes Fixture", orderIndex: 2)
        let windows = [currentFront, staleMiddle, currentBack]

        XCTAssertEqual(WindowModel.currentIDs(in: windows), [701, 702, 703])
        XCTAssertEqual(WindowModel.staleWindows(windows, retainingIDs: [701, 703]).map(\.id), [702])
        XCTAssertEqual(WindowModel.removingStale(windows, retainingIDs: [701, 703]).map(\.id), [701, 703])
    }

    func testDictionaryMappingRejectsMalformedAndBoundarySnapshots() {
        let mapper = MacWindowModelMapper()
        let valid: [String: Any] = [
            kCGWindowNumber as String: NSNumber(value: 901),
            kCGWindowOwnerPID as String: NSNumber(value: 1201),
            kCGWindowOwnerName as String: "Dictionary Fixture",
            kCGWindowName as String: "Mapped",
            kCGWindowBounds as String: ["X": 1, "Y": 2, "Width": 300, "Height": 200],
            kCGWindowLayer as String: NSNumber(value: 0),
            kCGWindowAlpha as String: NSNumber(value: 1),
            kCGWindowIsOnscreen as String: NSNumber(value: true),
        ]
        let missingOwner = valid.merging([kCGWindowOwnerName as String: NSNull()]) { _, new in new }
        let negativeID = valid.merging([kCGWindowNumber as String: NSNumber(value: -1)]) { _, new in new }
        let overflowingPID = valid.merging([kCGWindowOwnerPID as String: NSNumber(value: Int64(Int32.max) + 1)]) { _, new in new }

        let models = mapper.mapDictionaries([valid, missingOwner, negativeID, overflowingPID])

        XCTAssertEqual(models.map(\.id), [901])
        XCTAssertEqual(models[0].applicationName, "Dictionary Fixture")
        XCTAssertEqual(models[0].title, "Mapped")
        XCTAssertEqual(models[0].bounds, WindowBounds(x: 1, y: 2, width: 300, height: 200))
    }

    func testOrderedForSwitchingIsDeterministicAfterProviderMappingAndFiltering() {
        let mapper = MacWindowModelMapper()
        let snapshots = [
            MacWindowSnapshot(
                windowID: 803,
                ownerPID: 1003,
                ownerName: "Mail Fixture",
                windowTitle: "Back",
                bounds: WindowBounds(x: 0, y: 0, width: 400, height: 400)
            ),
            MacWindowSnapshot(
                windowID: 801,
                ownerPID: 1001,
                ownerName: "Alpha Notes",
                windowTitle: "Front",
                bounds: WindowBounds(x: 0, y: 0, width: 400, height: 400)
            ),
            MacWindowSnapshot(
                windowID: 802,
                ownerPID: 1002,
                ownerName: "Beta Calendar",
                windowTitle: "Hidden",
                bounds: WindowBounds(x: 0, y: 0, width: 400, height: 400)
            ),
        ]
        let applications: [Int32: MacApplicationSnapshot] = [
            1002: MacApplicationSnapshot(processIdentifier: 1002, localizedName: "Beta Calendar", isHidden: true)
        ]

        let mapped = mapper.map(snapshots: snapshots, applications: applications)
        let ordered = WindowModel.orderedForSwitching(mapped)
        let applicationThenTitle = WindowModel.orderedForSwitching(mapped, orderingMode: .applicationThenTitle)

        XCTAssertEqual(mapped.map(\.orderIndex), [0, 1, 2])
        XCTAssertEqual(ordered.map(\.id), [803, 801])
        XCTAssertEqual(applicationThenTitle.map(\.id), [801, 803])
    }

    private func makeWindow(
        id: WindowModel.ID,
        title: String,
        applicationName: String,
        processIdentifier: Int32 = 100,
        bounds: WindowBounds = WindowBounds(x: 10, y: 20, width: 640, height: 480),
        orderIndex: Int = 0,
        isMinimized: Bool = false,
        isVisible: Bool = true,
        shouldIgnore: Bool = false,
        isOnScreen: Bool = true,
        isStale: Bool = false
    ) -> WindowModel {
        WindowModel(
            id: id,
            title: title,
            applicationName: applicationName,
            processIdentifier: processIdentifier,
            bounds: bounds,
            orderIndex: orderIndex,
            isMinimized: isMinimized,
            isVisible: isVisible,
            shouldIgnore: shouldIgnore,
            isOnScreen: isOnScreen,
            isStale: isStale
        )
    }
}
