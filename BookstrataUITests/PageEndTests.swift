import XCTest

/// Scrolls each page to its very end. The last thing on it must be above the tabs, or above the button that stays at the bottom.
final class PageEndTests: ReaderTest {
    private struct Page {
        let step: Int, name: String, last: String
        /// What stays in place at the bottom. Without one, the last thing only has to be on the screen.
        var floor: String?
        var more: [String] = []
        /// What to tap to get there from the step.
        var go: [String] = []
    }

    // These two have no words of their own to look for.
    private static let date = "the date button", note = "the box for a note"

    private let pages = [
        Page(step: 11, name: "My stack", last: "Pride and Prejudice", floor: "Books"),
        Page(step: 11, name: "My stack as a loose pile", last: "Pride and Prejudice", floor: "Books", more: ["-stackStyle", "loosePile"]),
        Page(step: 11, name: "My stack as a bookshelf", last: "Pride and Prejudice", floor: "Books", more: ["-stackStyle", "bookshelf"]),
        // Thirteen books are more than the screen holds, on every iPhone.
        Page(step: 25, name: "My stack, longer than the screen", last: "Pride and Prejudice", floor: "Books"),
        Page(step: 15, name: "Want to read", last: "The Odyssey", floor: "Books"),
        Page(step: 13, name: "Year", last: "Dec", floor: "Books"),
        Page(step: 23, name: "December in books", last: "Share picture"),
        Page(step: 12, name: "A finished book", last: "Cover, stars and details", floor: "Read it again"),
        Page(step: 12, name: "A finished book, last button", last: "Delete this book"),
        Page(step: 16, name: "The price page", last: "Privacy"),
        Page(step: 18, name: "Goodreads", last: "Choose it here", floor: "Choose the file"),
        Page(step: 20, name: "Settings", last: "Delete all my books"),
        Page(step: 22, name: "Stack styles", last: "Unlimited gets a new style"),
        Page(step: 1, name: "The first page", last: "I have a Goodreads list"),
        Page(step: 5, name: "No camera", last: "Open iPhone Settings"),
        Page(step: 6, name: "Type it in", last: "Pages (optional)", floor: "Next"),
        Page(step: 7, name: "Add this book", last: "0 of 10 free books used"),
        Page(step: 9, name: "The page I'm on", last: "Save"),
        Page(step: 10, name: "Finished", last: PageEndTests.date, floor: "Add to my stack"),
        Page(step: 12, name: "Edit", last: "5 stars", floor: "Save", go: ["Cover, stars and details"]),
        Page(step: 12, name: "My note", last: PageEndTests.note, floor: "Save", go: ["My note"]),
        Page(step: 14, name: "Share my year", last: "Share picture"),
        Page(step: 16, name: "The price page, what you get", last: "Your month in books", floor: "$4.99"),
        Page(step: 17, name: "Thank you", last: "Thank you.", floor: "Start reading"),
        Page(step: 19, name: "Books found", last: "Unlimited brings in all", floor: "$4.99"),
        Page(step: 20, name: "Back up my books", last: "One row for each book", floor: "Save a copy", go: ["Back up my books"]),
        Page(step: 20, name: "Privacy", last: "Apple handles the subscription", floor: "Read it on our website", go: ["Privacy"]),
        Page(step: 20, name: "Get help", last: "Tap the book in your stack", floor: "Write to us", go: ["Get help"]),
        Page(step: 26, name: "Same place, any copy", last: "These are close, not exact"),
    ]

    func testTheEndOfEachPageCanBeRead() { check([]) }

    func testTheEndOfEachPageCanBeReadAtTheLargestLetters() {
        check(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    private func check(_ letters: [String]) {
        var found: [String] = []
        for page in pages {
            open(step: page.step, ["-picturePrice", "YES"] + page.more + letters)
            _ = app.staticTexts.firstMatch.waitForExistence(timeout: 10)
            for name in page.go { tap(name) }
            let end = scrollToTheEnd(page.last, above: page.floor.flatMap { lowest($0, \.minY) } ?? app.frame.maxY)
            let floor = page.floor.flatMap { lowest($0, \.minY) } ?? app.frame.maxY
            if !letters.isEmpty, !page.go.isEmpty { picture("\(page.name), largest letters") }
            if let end {
                print("NOTE \(page.name): ends at \(Int(end)), room until \(Int(floor))")
                // With the largest letters the price scrolls along, and both end up above the screen.
                if end > floor + 1 || (end <= 0 && floor - end > 300) { found.append("AUDIT \(page.name): '\(page.last)' ends at \(Int(end)), but there is only room until \(Int(floor))") }
            } else {
                found.append("AUDIT \(page.name): '\(page.last)' is not there")
            }
            if page.floor != nil, floor == app.frame.maxY { found.append("AUDIT \(page.name): nothing called '\(page.floor!)' at the bottom") }
            app.terminate()
        }
        for line in found { print(line) }
        XCTAssertTrue(found.isEmpty, "\(found.count) problems, listed as AUDIT in the log")
    }

    /// Swipes up until the last thing stops moving, and says where it ends.
    /// The finger starts above the fixed buttons, because a swipe on a button moves nothing.
    private func scrollToTheEnd(_ last: String, above floor: CGFloat) -> CGFloat? {
        var before = lowest(last, \.maxY)
        let corner = app.coordinate(withNormalizedOffset: .zero), middle = app.frame.midX
        let start = corner.withOffset(CGVector(dx: middle, dy: max(160, min(app.frame.midY, floor - 30))))
        for _ in 0..<40 {
            start.press(forDuration: 0.05, thenDragTo: corner.withOffset(CGVector(dx: middle, dy: 70)), withVelocity: .fast, thenHoldForDuration: 0)
            let now = lowest(last, \.maxY)
            if now != nil, now == before { break }
            before = now
        }
        return before
    }

    /// A book's title is also on its cover and its button. Only the lowest one counts.
    private func lowest(_ label: String, _ edge: KeyPath<CGRect, CGFloat>) -> CGFloat? {
        let all = switch label {
        case PageEndTests.date: app.datePickers
        case PageEndTests.note: app.textViews
        default: app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", label))
        }
        return all.allElementsBoundByIndex.map(\.frame).filter { !$0.isEmpty }.map { $0[keyPath: edge] }.max()
    }
}
