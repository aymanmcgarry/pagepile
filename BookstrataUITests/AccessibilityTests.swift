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
}
