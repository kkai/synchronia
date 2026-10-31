import XCTest

/// Captures App Store screenshots as test attachments.
/// Run on the device whose resolution matches the target slot
/// (iPhone 16 Pro Max for 6.9", iPad Pro 13" for the iPad set), then export:
///   xcrun xcresulttool export attachments --path <bundle>.xcresult --output-path <dir>
final class AppStoreScreenshots: XCTestCase {

    @MainActor
    func testCaptureScreenshots() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo"]
        // Launch twice: a cold launch right after another app was foregrounded
        // leaves a back-breadcrumb in the status bar; relaunching clears it
        app.launch()
        app.terminate()
        app.launch()

        let slider = app.descendants(matching: .any).matching(identifier: "timeSlider").firstMatch
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        sleep(1)

        attach(app, name: "01-city-list")

        // Scrub forward so day/night states and DAY badges vary
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.4))
        let end = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.4))
        start.press(forDuration: 0.1, thenDragTo: end)
        sleep(3)
        attach(app, name: "02-scrubbed")

        // The add-city sheet
        app.buttons["plus"].tap()
        let title = app.staticTexts["Add City"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        sleep(1)
        attach(app, name: "03-add-city")
    }

    @MainActor
    private func attach(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
