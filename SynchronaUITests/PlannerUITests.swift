import XCTest

/// The planner (`LedgerLayout.planner`): a regular-width window that is wider
/// than tall. Runs on an iPad in landscape, which gets the same layout as
/// iPhone Duo's inner display in landscape; skipped on an iPhone.
final class PlannerUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad,
                          "The planner needs a regular-width window (iPad, iPhone Duo inner display)")
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
        super.tearDown()
    }

    @MainActor
    func testDraggingTheGridScrubsAndTheTimeSurvivesTurningTheDevice() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo"]
        XCUIDevice.shared.orientation = .landscapeLeft
        app.launch()

        let axis = app.descendants(matching: .any).matching(identifier: "plannerTime").firstMatch
        XCTAssertTrue(axis.waitForExistence(timeout: 5), "Landscape on regular width shows the planner")
        // The grid is the scrubber, so the strip is gone.
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "timeSlider").firstMatch.exists)

        let readout = app.staticTexts["selectionReadout"]
        XCTAssertTrue(readout.label.hasPrefix("Drag across the bands"), "got \(readout.label)")

        // Drag along a row's band, from a quarter of the way in to near the end.
        let row = app.descendants(matching: .any).matching(identifier: "plannerRow-Tokyo").firstMatch
        XCTAssertTrue(row.exists)
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = row.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end)
        sleep(1)

        let pinned = readout.label
        XCTAssertTrue(pinned.hasPrefix("Pinned · "), "Dragging the grid pins a time, got \(pinned)")
        // Snapped to five minutes, like the strip.
        let minutes = pinned.firstMatch(of: /:(\d\d)/).flatMap { Int($0.1) } ?? -1
        XCTAssertEqual(minutes % 5, 0, "got \(pinned)")

        // Turning the device swaps the planner for the ledger and its strip;
        // the scrubbed time is the store's, so it stays.
        XCUIDevice.shared.orientation = .portrait
        let slider = app.descendants(matching: .any).matching(identifier: "timeSlider").firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["selectionReadout"].label, pinned)
    }
}
