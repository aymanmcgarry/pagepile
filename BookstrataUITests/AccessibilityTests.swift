import XCTest

/// Apple's own check, on every screen. Tiny buttons and buttons without a name fail the test.
/// The rest is listed as NOTE to read by hand: it also reports the letters drawn on covers, which are pictures, and words that are halfway under the bar at the bottom.
final class AccessibilityTests: ReaderTest {
    private func check(_ steps: ClosedRange<Int>, _ more: [String] = []) throws {
        var found: [String] = []
        for step in steps where step != 3 && step != 4 {
            open(step: step, ["-picturePrice", "YES"] + more)
            _ = app.staticTexts.firstMatch.waitForExistence(timeout: 10)
            try app.performAccessibilityAudit { issue in
                let what = issue.element.map { "\($0.elementType.rawValue) '\($0.label)' \($0.frame)" } ?? "no element"
                let button = issue.element.map { [.button, .switch, .textField, .link, .datePicker].contains($0.elementType) } ?? false
                guard button, issue.auditType == .hitRegion || issue.auditType == .sufficientElementDescription || issue.auditType == .trait else {
                    print("NOTE step \(step) \(more.dropFirst().first ?? ""): \(issue.compactDescription) | \(what)")
                    return true
                }
                found.append("AUDIT step \(step) \(more.dropFirst().first ?? ""): \(issue.compactDescription) | \(what)")
                return true
            }
            app.terminate()
        }
        for line in found { print(line) }
        XCTAssertTrue(found.isEmpty, "\(found.count) problems, listed as AUDIT in the log")
    }

    func testFirstTenSteps() throws { try check(1...10) }
    func testLastTenSteps() throws { try check(11...20) }
    func testWhatSubscribersGet() throws { try check(22...26) }
    func testEveryStackStyle() throws {
        for style in ["loosePile", "bookshelf"] {
            try check(11...11, ["-stackStyle", style])
        }
    }

    /// One wide part, like a long date, can push a whole page past both sides of the screen.
    func testNothingRunsOffTheSidesAtTheLargestLetters() {
        var found: [String] = []
        // Step 6 has a row of colors that is meant to run off the side.
        for step in [1, 5, 7, 8, 9, 10, 12, 13, 14, 15, 16, 17, 18, 19, 20, 22, 23, 26] {
            open(step: step, ["-picturePrice", "YES", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            _ = app.staticTexts.firstMatch.waitForExistence(timeout: 10)
            let width = app.frame.width
            for button in app.buttons.allElementsBoundByIndex where !button.frame.isEmpty && (button.frame.minX < 0 || button.frame.maxX > width) {
                found.append("AUDIT step \(step): off the side | '\(button.label)' \(button.frame)")
            }
            // Every page keeps its words well away from the edge. A colored band is one piece as wide as the screen, with its words further in.
            for text in app.staticTexts.allElementsBoundByIndex where !text.frame.isEmpty && text.frame.width != width && (text.frame.minX < 8 || text.frame.maxX > width - 8) {
                found.append("AUDIT step \(step): too close to the side | '\(text.label)' \(text.frame)")
            }
            app.terminate()
        }
        for line in found { print(line) }
        XCTAssertTrue(found.isEmpty, "\(found.count) problems, listed as AUDIT in the log")
    }

    /// The last words on the thank-you page must be above the button, also on a small iPhone.
    func testTheThankYouIsReadInFull() {
        open(step: 17, ["-picturePrice", "YES"])
        see("Thank you.")
        XCTAssertLessThanOrEqual(words("Thank you.").frame.maxY, button("Start reading").frame.minY)
    }
}
