import XCTest

final class SynchronaUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDraggingBottomSliderChangesCardTimes() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()

        let slider = app.scrollViews["timeSlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5), "Bottom time slider should exist")

        let timeBefore = firstCardTimeLabel(app)
        XCTAssertFalse(timeBefore.isEmpty, "Should find a card time label")

        // Drag the scrubber right-to-left: moves forward in time by ~3-4 hours
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4))
        let end = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4))
        start.press(forDuration: 0.1, thenDragTo: end)

        // Let deceleration and the 5-minute snap settle
        sleep(2)

        let timeAfter = firstCardTimeLabel(app)
        XCTAssertNotEqual(timeBefore, timeAfter, "Dragging the slider must update card times")

        // Verify 5-minute snapping: "h:mm" minutes divisible by 5
        let parts = timeAfter.split(separator: ":")
        XCTAssertEqual(parts.count, 2, "Time label should be h:mm, got \(timeAfter)")
        let minutes = Int(parts[1]) ?? -1
        XCTAssertEqual(minutes % 5, 0, "Time should snap to 5-minute intervals, got \(timeAfter)")
    }

    @MainActor
    func testVerticalListScrollDoesNotChangeTime() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()

        let slider = app.scrollViews["timeSlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))

        let timeBefore = firstCardTimeLabel(app)

        // Swipe vertically on the city list area (above the slider)
        let listStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
        let listEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
        listStart.press(forDuration: 0.1, thenDragTo: listEnd)
        sleep(1)

        let timeAfter = firstCardTimeLabel(app)
        XCTAssertEqual(timeBefore, timeAfter, "Vertical scrolling must not change the time")
    }

    @MainActor
    func testSliderMovesAllCityCardsTogether() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()

        let slider = app.scrollViews["timeSlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))

        // Add Tokyo via the city search sheet
        app.buttons["plus"].tap()
        let tokyoRow = app.staticTexts["Tokyo"]
        XCTAssertTrue(tokyoRow.waitForExistence(timeout: 5), "Tokyo should appear in the city list")
        tokyoRow.tap()

        let tokyoTime = app.staticTexts["cardTime-Tokyo"]
        XCTAssertTrue(tokyoTime.waitForExistence(timeout: 5), "Tokyo card should appear")

        let localTime = app.staticTexts.matching(
            NSPredicate(format: "identifier BEGINSWITH 'cardTime-' AND identifier != 'cardTime-Tokyo'")
        ).firstMatch
        XCTAssertTrue(localTime.waitForExistence(timeout: 5))

        let tokyoBefore = tokyoTime.label
        let localBefore = localTime.label

        // Drag the scrubber to move time forward
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4))
        let end = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4))
        start.press(forDuration: 0.1, thenDragTo: end)
        sleep(2)

        XCTAssertNotEqual(tokyoTime.label, tokyoBefore, "Tokyo card must follow the slider")
        XCTAssertNotEqual(localTime.label, localBefore, "Local card must follow the slider")

        // Clean up: remove Tokyo via context menu so runs stay idempotent
        tokyoTime.press(forDuration: 1.5)
        let removeButton = app.buttons["Remove"]
        XCTAssertTrue(removeButton.waitForExistence(timeout: 5), "Context menu should offer Remove")
        removeButton.tap()
        XCTAssertTrue(waitForDisappearance(tokyoTime, timeout: 5), "Tokyo card should be removed")
    }

    private func waitForDisappearance(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func firstCardTimeLabel(_ app: XCUIApplication) -> String {
        let label = app.staticTexts.matching(
            NSPredicate(format: "identifier BEGINSWITH 'cardTime-'")
        ).firstMatch
        guard label.waitForExistence(timeout: 5) else { return "" }
        return label.label
    }
}
