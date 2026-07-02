import XCTest
@testable import CmdTabCore

final class WindowModelTests: XCTestCase {
    func testOrderedForSwitchingUsesFrontToBackOrderBeforeNames() {
        let backmost = makeWindow(id: 3, title: "Back", applicationName: "Alpha Notes", orderIndex: 20)
        let frontmost = makeWindow(id: 1, title: "Front", applicationName: "Zeta Mail", orderIndex: 1)
        let middle = makeWindow(id: 2, title: "Middle", applicationName: "Beta Calendar", orderIndex: 10)

        let ordered = WindowModel.orderedForSwitching([backmost, frontmost, middle])

        XCTAssertEqual(ordered.map(\.id), [1, 2, 3])
    }

    func testOrderedForSwitchingUsesDeterministicTieBreakers() {
        let sameOrderZeta = makeWindow(id: 40, title: "Beta", applicationName: "Zeta Writer", processIdentifier: 300, orderIndex: 4)
        let sameOrderAlphaBeta = makeWindow(id: 30, title: "Beta", applicationName: "Alpha Browser", processIdentifier: 300, orderIndex: 4)
        let sameOrderAlphaAlpha = makeWindow(id: 20, title: "Alpha", applicationName: "Alpha Browser", processIdentifier: 400, orderIndex: 4)
        let sameOrderAlphaAlphaLowerPID = makeWindow(id: 10, title: "Alpha", applicationName: "Alpha Browser", processIdentifier: 200, orderIndex: 4)

        let ordered = WindowModel.orderedForSwitching([
            sameOrderZeta,
            sameOrderAlphaBeta,
            sameOrderAlphaAlpha,
            sameOrderAlphaAlphaLowerPID,
        ])

        XCTAssertEqual(ordered.map(\.id), [10, 20, 30, 40])
    }

    func testApplicationThenTitleOrderingIgnoresFrontToBackUntilTieBreaker() {
        let laterFrontmost = makeWindow(id: 3, title: "Window", applicationName: "Beta App", orderIndex: 1)
        let earlierBackmost = makeWindow(id: 2, title: "Window", applicationName: "Alpha App", orderIndex: 20)
        let titleTieBreaker = makeWindow(id: 1, title: "Alpha", applicationName: "Alpha App", orderIndex: 30)

        let ordered = WindowModel.orderedForSwitching(
            [laterFrontmost, earlierBackmost, titleTieBreaker],
            orderingMode: .applicationThenTitle
        )

        XCTAssertEqual(ordered.map(\.id), [1, 2, 3])
    }

    func testEligibleFilteringRemovesNonSwitchableRecords() {
        let visible = makeWindow(id: 1, title: "Visible", applicationName: "Files")
        let minimized = makeWindow(id: 2, title: "Minimized", applicationName: "Files", isMinimized: true)
        let hidden = makeWindow(id: 3, title: "Hidden", applicationName: "Files", isVisible: false)
        let ignored = makeWindow(id: 4, title: "Ignored", applicationName: "Files", shouldIgnore: true)
        let emptyBounds = makeWindow(id: 5, title: "Empty", applicationName: "Files", bounds: WindowBounds(x: 0, y: 0, width: 0, height: 400))

        let eligible = WindowModel.filterEligible([visible, minimized, hidden, ignored, emptyBounds])

        XCTAssertEqual(eligible.map(\.id), [1])
        XCTAssertTrue(visible.isEligibleForSwitching)
        XCTAssertFalse(minimized.isEligibleForSwitching)
        XCTAssertFalse(hidden.isEligibleForSwitching)
        XCTAssertFalse(ignored.isEligibleForSwitching)
        XCTAssertFalse(emptyBounds.isEligibleForSwitching)
    }

    func testEligibleFilteringCanIncludeMinimizedWindows() {
        let visible = makeWindow(id: 1, title: "Visible", applicationName: "Files")
        let minimized = makeWindow(id: 2, title: "Minimized", applicationName: "Files", isMinimized: true)

        let eligible = WindowModel.filterEligible([visible, minimized], includeMinimized: true)

        XCTAssertEqual(eligible.map(\.id), [1, 2])
    }

    func testOrderedForSwitchingFiltersBeforeSorting() {
        let ineligibleFrontmost = makeWindow(id: 1, title: "Front", applicationName: "Ignored", orderIndex: 0, shouldIgnore: true)
        let eligibleBackmost = makeWindow(id: 2, title: "Back", applicationName: "Kept", orderIndex: 99)

        let ordered = WindowModel.orderedForSwitching([ineligibleFrontmost, eligibleBackmost])

        XCTAssertEqual(ordered.map(\.id), [2])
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
        shouldIgnore: Bool = false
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
            shouldIgnore: shouldIgnore
        )
    }
}
