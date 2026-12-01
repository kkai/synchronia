import XCTest

/// Runs Apple's accessibility audit on the main screen and the Add City sheet.
/// Every issue is printed; the test fails on any issue not in `isAccepted`.
final class AccessibilityAuditTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    @MainActor
    func testMainScreenAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo"]
        app.launch()
        XCTAssertTrue(app.staticTexts["synchrona"].waitForExistence(timeout: 5)
                      || app.otherElements.firstMatch.waitForExistence(timeout: 5))
        try audit(app, screen: "main")
    }

    /// The second palette gets the same audit, contrast included, in both
    /// appearances it will be seen in.
    @MainActor
    func testMainScreenAuditInGruvbox() throws {
        for appearance in [XCUIDevice.Appearance.dark, .light] {
            XCUIDevice.shared.appearance = appearance
            let app = XCUIApplication()
            app.launchArguments = ["-uitest-demo", "-uitest-palette", "gruvbox"]
            app.launch()
            XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 5))
            try audit(app, screen: "main, gruvbox \(appearance == .dark ? "dark" : "light")")
            app.terminate()
        }
        XCUIDevice.shared.appearance = .dark
    }

    @MainActor
    func testAddCityAudit() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest-demo"]
        app.launch()
        let add = app.buttons["Add City"]
        guard add.waitForExistence(timeout: 5) else {
            XCTFail("No button labelled \"Add City\""); return
        }
        add.tap()
        sleep(1)
        try audit(app, screen: "add city")
    }

    @MainActor
    private func audit(_ app: XCUIApplication, screen: String) throws {
        var issues: [String] = []
        try app.performAccessibilityAudit { issue in
            let e = issue.element
            let what = e.map { "\($0.elementType.rawValue) '\($0.label)' id='\($0.identifier)' frame=\(Int($0.frame.minX)),\(Int($0.frame.minY)) \(Int($0.frame.width))x\(Int($0.frame.height))" } ?? "-"
            if !Self.isAccepted(issue) {
                issues.append("[\(screen)] \(issue.compactDescription) | \(what) | \(issue.detailedDescription.prefix(120))")
            }
            return true
        }
        issues.forEach { print("AUDIT", $0) }
        XCTAssertTrue(issues.isEmpty, "\(issues.count) accessibility issue(s) on \(screen):\n" + issues.joined(separator: "\n"))
    }

    /// Findings checked by hand on 2026-10-31 and left as they are:
    /// - No element: the audit can't attribute them. They come from text inside
    ///   the combined card and row elements (custom Fira fonts, which do scale:
    ///   checked at AX5) and from system chrome on the sheet.
    /// - The wordmark is capped so the header can't collide at AX sizes.
    /// - The sheet's Cancel button and search field are system controls.
    /// - 2026-11-27: "Contrast nearly passed" on the Add City rows' zone
    ///   abbreviations ("CET", "EST"). Mist on the row measures 4.9:1 dark and
    ///   6:1 light by colour, and the audit flagged it in two runs of four with
    ///   nothing changed: it samples the drawn pixels of 11pt mono. Only the
    ///   "nearly" verdict on a short capitalised label is let through; a real
    ///   contrast failure still fails.
    private static func isAccepted(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        guard let element = issue.element else { return true }
        if issue.auditType == .contrast,
           issue.compactDescription.localizedCaseInsensitiveContains("nearly passed"),
           element.label.range(of: #"^[A-Z][A-Z0-9+\-]{1,5}$"#, options: .regularExpression) != nil {
            return true
        }
        let capped = ["synchrona", "Cancel"]
        if issue.auditType == .dynamicType, capped.contains(element.label) { return true }
        if issue.auditType == .textClipped, element.elementType == .searchField { return true }
        return false
    }
}
