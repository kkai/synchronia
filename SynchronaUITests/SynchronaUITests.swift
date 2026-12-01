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

        let slider = app.descendants(matching: .any).matching(identifier: "timeSlider").firstMatch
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

        let slider = app.descendants(matching: .any).matching(identifier: "timeSlider").firstMatch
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

        let slider = app.descendants(matching: .any).matching(identifier: "timeSlider").firstMatch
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

        let tokyoBefore = clockReading(tokyoTime.label)
        let localBefore = clockReading(localTime.label)

        // Drag the scrubber to move time forward
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4))
        let end = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4))
        start.press(forDuration: 0.1, thenDragTo: end)
        sleep(2)

        XCTAssertNotEqual(clockReading(tokyoTime.label), tokyoBefore, "Tokyo card must follow the slider")
        XCTAssertNotEqual(clockReading(localTime.label), localBefore, "Local card must follow the slider")

        // Clean up: remove Tokyo via context menu so runs stay idempotent
        tokyoTime.press(forDuration: 1.5)
        let removeButton = app.buttons["Remove"]
        XCTAssertTrue(removeButton.waitForExistence(timeout: 5), "Context menu should offer Remove")
        removeButton.tap()
        XCTAssertTrue(waitForDisappearance(tokyoTime, timeout: 5), "Tokyo card should be removed")
    }

    @MainActor
    func testSwipeDeletesACityButNeverTheLocalOne() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()

        app.buttons["plus"].tap()
        let tokyoRow = app.staticTexts["Tokyo"]
        XCTAssertTrue(tokyoRow.waitForExistence(timeout: 5))
        tokyoRow.tap()

        let tokyoTime = app.staticTexts["cardTime-Tokyo"]
        XCTAssertTrue(tokyoTime.waitForExistence(timeout: 5))

        tokyoTime.swipeLeft()
        let delete = app.buttons["Delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "Swiping a city should offer Delete")
        delete.tap()
        XCTAssertTrue(waitForDisappearance(tokyoTime, timeout: 5), "Tokyo card should be removed")

        // The local city is the reference row: swiping it offers nothing.
        let localTime = app.staticTexts.matching(
            NSPredicate(format: "identifier BEGINSWITH 'cardTime-'")
        ).firstMatch
        XCTAssertTrue(localTime.waitForExistence(timeout: 5))
        localTime.swipeLeft()
        XCTAssertFalse(app.buttons["Delete"].waitForExistence(timeout: 2),
                       "The local city must not be deletable")
    }

    @MainActor
    func testSearchMarksCitiesAlreadyAdded() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo"]
        app.launch()

        app.buttons["plus"].tap()
        let tokyoRow = app.buttons.containing(NSPredicate(format: "label CONTAINS 'Tokyo'")).firstMatch
        XCTAssertTrue(tokyoRow.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Already added"].exists, "Demo cities are marked as added")
        XCTAssertFalse(tokyoRow.isEnabled, "An added city cannot be added twice")
    }

    @MainActor
    func testSettingsSwitchesTheClockFormat() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()

        // Each card is one element whose label reads "City, 9:35 PM, …".
        let meridiem = app.staticTexts.matching(
            NSPredicate(format: "identifier BEGINSWITH 'cardTime-' AND (label CONTAINS ' AM' OR label CONTAINS ' PM')")
        ).firstMatch

        chooseClock("24-hour", in: app)
        XCTAssertTrue(waitForDisappearance(meridiem, timeout: 5), "24-hour cards carry no AM/PM")
        let time = firstCardTimeLabel(app)
        XCTAssertEqual(time.split(separator: ":").first?.count, 2, "24-hour times are zero-padded, got \(time)")

        chooseClock("12-hour", in: app)
        XCTAssertTrue(meridiem.waitForExistence(timeout: 5), "12-hour cards carry AM/PM")

        // Leave the preference as other tests expect it.
        chooseClock("Follow system", in: app)
    }

    /// Changing the palette must not close the sheet it is chosen in (a
    /// rebuilt view tree would), and the choice is kept.
    @MainActor
    func testSettingsSwitchesThePaletteInPlace() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-reset"]
        app.launch()

        app.buttons["Settings"].tap()
        let picker = app.buttons["palettePicker"]
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        app.buttons["Gruvbox"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 3), "the sheet stays up")
        XCTAssertTrue(picker.label.contains("Gruvbox") || (picker.value as? String)?.contains("Gruvbox") == true,
                      "the picker shows the new palette, got '\(picker.label)' / '\(String(describing: picker.value))'")

        // Appearance sits beside it and also leaves the sheet up.
        let appearance = app.buttons["appearancePicker"]
        XCTAssertTrue(appearance.exists)
        appearance.tap()
        app.buttons["Dark"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 3), "the sheet stays up")

        // Leave the preferences as other tests expect them.
        appearance.tap()
        app.buttons["System"].tap()
        // The scheme change redraws the sheet; a tap that lands mid-redraw
        // opens nothing, so try once more.
        picker.tap()
        if !app.buttons["Instrument"].waitForExistence(timeout: 2) { picker.tap() }
        app.buttons["Instrument"].tap()
        app.buttons["Done"].tap()
    }

    /// A week before New York's spring change its row says so; Tokyo's,
    /// with no daylight saving and no change of yours that week, says nothing.
    @MainActor
    func testRowsWarnOfAClockChange() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo", "-uitest-date", "2026-03-04T12:00:00Z"]
        app.launch()
        let newYork = app.staticTexts["cardTime-New York"]
        XCTAssertTrue(newYork.waitForExistence(timeout: 5))
        XCTAssertTrue(newYork.label.contains("changes clocks Sunday: your gap goes from"),
                      "got: \(newYork.label)")
        XCTAssertFalse(app.staticTexts["cardTime-Tokyo"].label.contains("clocks"))
    }

    /// Copy a time, tap the paste button: the rows jump there and the bar
    /// says what was read.
    @MainActor
    func testPastingATimePinsIt() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo"]
        app.launch()
        UIPasteboard.general.string = "Can we talk at 3:30pm JST?"
        let paste = app.buttons["pasteTime"]
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        paste.tap()
        let readout = app.staticTexts["selectionReadout"]
        XCTAssertTrue(readout.waitForExistence(timeout: 5))
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label CONTAINS 'JST is'"), object: readout)
        XCTAssertEqual(XCTWaiter().wait(for: [expectation], timeout: 5), .completed,
                       "the bar names the reading, got: \(readout.label)")
        XCTAssertTrue(app.staticTexts["cardTime-Tokyo"].label.contains("3:30") ||
                      app.staticTexts["cardTime-Tokyo"].label.contains("15:30"),
                      "Tokyo shows 3:30 PM, got: \(app.staticTexts["cardTime-Tokyo"].label)")
        XCTAssertTrue(app.buttons["nowButton"].exists, "pinned, so Now is offered")
    }

    @MainActor
    func testHoldAndDragReordersAndTheOrderSurvivesRelaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo"]
        app.launch()

        let tokyo = app.staticTexts["cardTime-Tokyo"]
        let newYork = app.staticTexts["cardTime-New York"]
        XCTAssertTrue(tokyo.waitForExistence(timeout: 5))
        XCTAssertLessThan(newYork.frame.minY, tokyo.frame.minY, "Demo order puts New York above Tokyo")

        // Hold Tokyo to lift it, then drag it above New York.
        tokyo.press(forDuration: 1.0, thenDragTo: newYork, withVelocity: .slow,
                    thenHoldForDuration: 0.5)
        sleep(1)
        // A hold that ends without movement opens the context menu; dismiss it
        // if the drag was read that way so the assertion below reports clearly.
        if app.buttons["Remove"].exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
        }
        XCTAssertLessThan(tokyo.frame.minY, newYork.frame.minY, "Tokyo should now sit above New York")

        // Relaunch without -uitest-demo, which would rebuild the demo order.
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(tokyo.waitForExistence(timeout: 5))
        XCTAssertLessThan(tokyo.frame.minY, newYork.frame.minY, "The new order must survive a relaunch")
    }

    private func chooseClock(_ title: String, in app: XCUIApplication) {
        app.buttons["Settings"].tap()
        let option = app.buttons[title]
        XCTAssertTrue(option.waitForExistence(timeout: 5), "Settings should list \(title)")
        option.tap()
        app.buttons["Done"].tap()
    }

    private func waitForDisappearance(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// The card's clock reading, "h:mm" or "HH:mm", out of its spoken label
    /// ("Tokyo, 9:35 PM, tomorrow, night").
    private func firstCardTimeLabel(_ app: XCUIApplication) -> String {
        let label = app.staticTexts.matching(
            NSPredicate(format: "identifier BEGINSWITH 'cardTime-'")
        ).firstMatch
        guard label.waitForExistence(timeout: 5) else { return "" }
        return clockReading(label.label)
    }

    private func clockReading(_ label: String) -> String {
        guard let range = label.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression) else { return "" }
        return String(label[range])
    }
}
