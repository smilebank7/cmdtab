import XCTest
@testable import CmdTabCore

final class SwitcherStateTests: XCTestCase {
    func testShowingSelectsFirstWindowAndPreservesExistingSelection() {
        let first = makeWindow(id: 1, title: "One")
        let second = makeWindow(id: 2, title: "Two")

        let initial = SwitcherState(windows: [first, second], selectedWindowID: second.id, isVisible: false)
        let shown = initial.showing(windows: [first, second])

        XCTAssertTrue(shown.isVisible)
        XCTAssertEqual(shown.selectedWindowID, second.id)
        XCTAssertEqual(SwitcherState().showing(windows: [first, second]).selectedWindowID, first.id)
    }

    func testSelectionWrapsForwardAndBackward() {
        let windows = [makeWindow(id: 1, title: "One"), makeWindow(id: 2, title: "Two")]
        let state = SwitcherState(windows: windows, selectedWindowID: 1, isVisible: true)

        XCTAssertEqual(state.selectingNext().selectedWindowID, 2)
        XCTAssertEqual(state.selectingNext().selectingNext().selectedWindowID, 1)
        XCTAssertEqual(state.selectingPrevious().selectedWindowID, 2)
    }

    func testFocusFailureSchemasAreStable() {
        XCTAssertEqual(FocusFailure.accessibilityDenied().code, .accessibilityDenied)
        XCTAssertEqual(FocusFailure.appProcessUnavailable(pid: 42).code, .appProcessUnavailable)
        XCTAssertEqual(FocusFailure.windowNotFound(title: "Missing").code, .windowNotFound)
        XCTAssertEqual(FocusFailure.focusRefused(title: "Refused").code, .focusRefused)
        XCTAssertEqual(FocusFailure.unsupportedWindow(title: "Ambiguous").code, .unsupportedWindow)
    }

    func testWindowPreviewTracksUnavailableAndImageBackedStates() {
        let emptyPreview = WindowPreview(
            windowID: 7,
            size: WindowBounds(x: 0, y: 0, width: 200, height: 120),
            unavailableReason: "Screen Recording permission is required for window thumbnails."
        )
        XCTAssertFalse(emptyPreview.hasImage)
        XCTAssertEqual(emptyPreview.unavailableReason, "Screen Recording permission is required for window thumbnails.")

        let imagePreview = WindowPreview(
            windowID: 7,
            size: WindowBounds(x: 0, y: 0, width: 200, height: 120),
            imageData: Data([0x89, 0x50, 0x4E, 0x47]),
            pixelWidth: 100,
            pixelHeight: 60,
            contentType: "image/png"
        )
        XCTAssertTrue(imagePreview.hasImage)
        XCTAssertEqual(imagePreview.pixelWidth, 100)
        XCTAssertEqual(imagePreview.pixelHeight, 60)
        XCTAssertEqual(imagePreview.contentType, "image/png")
    }

    func testFocusWindowMatcherRequiresUniqueTitleOrBoundsMatch() {
        let window = makeWindow(id: 10, title: "Report")

        XCTAssertEqual(
            FocusWindowMatcher.bestMatch(
                for: window,
                candidates: [
                    FocusWindowCandidate(title: "Report", bounds: WindowBounds(x: 1, y: 1, width: 80, height: 80)),
                    FocusWindowCandidate(title: "Report", bounds: WindowBounds(x: 0, y: 0, width: 100, height: 100)),
                ]
            ),
            .matched(1)
        )
        XCTAssertEqual(
            FocusWindowMatcher.bestMatch(
                for: window,
                candidates: [
                    FocusWindowCandidate(title: "Report", bounds: nil),
                    FocusWindowCandidate(title: "Report", bounds: nil),
                ]
            ),
            .ambiguous
        )
        XCTAssertEqual(
            FocusWindowMatcher.bestMatch(
                for: makeWindow(id: 11, title: ""),
                candidates: [
                    FocusWindowCandidate(title: nil, bounds: WindowBounds(x: 0, y: 0, width: 100, height: 100)),
                    FocusWindowCandidate(title: nil, bounds: WindowBounds(x: 20, y: 20, width: 100, height: 100)),
                ]
            ),
            .matched(0)
        )
    }

    func testInMemorySwitcherPresenterExercisesPresentationSeam() {
        let presenter = InMemorySwitcherPresenter()
        let windows = [makeWindow(id: 1, title: "One"), makeWindow(id: 2, title: "Two")]

        presenter.present(windows: windows, selectedWindowID: nil)
        XCTAssertEqual(presenter.state, .showing)
        XCTAssertEqual(presenter.selectedWindowID, 1)
        XCTAssertEqual(presenter.windows, windows)

        presenter.updateSelection(windowID: 2)
        XCTAssertEqual(presenter.selectedWindowID, 2)

        presenter.dismiss(commitSelection: true)
        XCTAssertEqual(presenter.state, .hidden)
        XCTAssertTrue(presenter.lastDismissCommittedSelection)
    }

    private func makeWindow(id: WindowModel.ID, title: String) -> WindowModel {
        WindowModel(
            id: id,
            title: title,
            applicationName: "Fixture",
            processIdentifier: 100,
            bounds: WindowBounds(x: 0, y: 0, width: 100, height: 100),
            orderIndex: Int(id)
        )
    }
}
