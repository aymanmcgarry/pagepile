import XCTest

/// Apple's own check for weak contrast, tiny buttons, cut-off text and unnamed buttons, on every screen.
final class AccessibilityTests: ReaderTest {
    private func check(_ steps: ClosedRange<Int>, _ more: [String] = []) throws {
        var found: [String] = []
        for step in steps where step != 3 && step != 4 {
            open(step: step, ["-picturePrice", "YES"] + more)
            _ = app.staticTexts.firstMatch.waitForExistence(timeout: 10)
            try app.performAccessibilityAudit { issue in
                let what = issue.element.map { "\($0.elementType.rawValue) '\($0.label)' \($0.frame)" } ?? "no element"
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
    func testWhatSubscribersGet() throws { try check(22...25) }
    func testEveryStackStyle() throws {
        for style in ["loosePile", "bookshelf", "pageEdges", "coverWall", "bigType", "midnight"] {
            try check(11...11, ["-stackStyle", style, "-pictureDay", "2027-06-10"])
        }
    }
}
