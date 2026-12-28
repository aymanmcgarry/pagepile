import XCTest

/// Apple's own check, on every screen. Tiny buttons, buttons without a name and words that are cut off fail the test.
/// The rest is listed as NOTE to read by hand: it also reports the letters drawn on covers, which are pictures, and words that are halfway under the bar at the bottom.
final class AccessibilityTests: ReaderTest {
    /// A title that is too long for a cover or a band ends in dots, like the title on a real spine.
    private static let onCovers: Set = [
        "Pride and Prejudice", "Frankenstein", "Dracula", "Jane Eyre", "The Invisible Man", "Emma", "Treasure Island", "Dubliners", "Persuasion", "Moby Dick",
        "The Odyssey", "Walden", "Middlemarch", "The Time Machine", "Jane Austen", "Harry Potter and the Prisoner of Azkaban", "The Cruel Prince", "Le Petit Prince",
    ]
    private static let round = ["Close", "Back", "Search my books", "Settings", "Share my year", "Book details", "Scan barcode", "Add a book"]
    /// Looked at by hand on Dec 27, 2026. The words inside the two pictures to share are drawn small on purpose, and nothing is cut off there.
    private static let lookedAt: [Int: Set<String>] = [
        2: ["Title or author"], 6: ["Title"],
        // A note is one line here. All of it is one tap further.
        11: ["Title or author"],
        12: ["The picnic on Box Hill. Read it again in summer."],
        14: ["3,024 pages", "Bookstrata", "My 2026 in books", "books"],
        // The strip of colors on top, which has no words.
        19: ["no element"], 27: ["no element"], 28: ["no element"],
        23: ["1,891", "2026 in books", "4.2", "Bookstrata", "December", "Longest", "Loved most", "Middlemarch, 880 pages", "books", "pages", "stars"],
        24: ["2026 in books", "23 days", "474", "Bookstrata", "July", "Loved most", "Read in", "book", "pages", "stars"],
    ]

    private func check(_ steps: [Int], _ more: [String] = [], go: [String] = []) throws {
        var found: [String] = []
        for step in steps where step != 3 && step != 4 {
            open(step: step, ["-picturePrice", "YES"] + more)
            _ = app.staticTexts.firstMatch.waitForExistence(timeout: 10)
            for name in go { tap(name) }
            if !go.isEmpty { sleep(1) }
            // Apple's check lets a small round button pass, so measure those here.
            for name in AccessibilityTests.round {
                for button in app.buttons.matching(NSPredicate(format: "label == %@", name)).allElementsBoundByIndex where !button.frame.isEmpty && min(button.frame.width, button.frame.height) < 43.5 {
                    found.append("AUDIT step \(step): '\(name)' is too small to tap \(button.frame)")
                }
            }
            // Apple's check now and then doesn't finish in time on a busy Mac. Then it starts over once.
            do { try audit(step, more, &found) } catch { try audit(step, more, &found) }
            app.terminate()
        }
        for line in Set(found).sorted() { print(line) }
        XCTAssertTrue(found.isEmpty, "\(found.count) problems, listed as AUDIT in the log")
    }

    private func audit(_ step: Int, _ more: [String], _ found: inout [String]) throws {
        var new: [String] = []
        defer { found += new }
        try app.performAccessibilityAudit { issue in
            let what = issue.element.map { "\($0.elementType.rawValue) '\($0.label)' \($0.frame)" } ?? "no element"
            let button = issue.element.map { [.button, .switch, .textField, .link, .datePicker].contains($0.elementType) } ?? false
            let label = issue.element?.label ?? "no element"
            let cutOff = issue.auditType == .textClipped && !AccessibilityTests.onCovers.contains(label) && AccessibilityTests.lookedAt[step]?.contains(label) != true
            guard cutOff || button && [.hitRegion, .sufficientElementDescription, .trait].contains(issue.auditType) else {
                print("NOTE step \(step) \(more.dropFirst().first ?? ""): \(issue.compactDescription) | \(what)")
                return true
            }
            new.append("AUDIT step \(step) \(more.dropFirst().first ?? ""): \(issue.compactDescription) | \(what)")
            return true
        }
    }

    func testFirstTenSteps() throws { try check(Array(1...10)) }
    func testLastTenSteps() throws { try check(Array(11...20)) }
    func testWhatSubscribersGet() throws { try check(Array(22...28)) }
    func testThePagesBehindThem() throws {
        for (step, name) in [(12, "Cover, stars and details"), (12, "My note"), (20, "Stack styles"), (20, "Import from Goodreads"), (20, "Back up my books"), (20, "Privacy"), (20, "Get help"), (11, "Search my books"), (15, "Cover of The Odyssey"), (9, "Book details")] {
            print("PAGE \(name)")
            try check([step], go: [name])
        }
    }
    func testEveryStackStyle() throws {
        for style in ["loosePile", "bookshelf"] {
            try check([11], ["-stackStyle", style])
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
