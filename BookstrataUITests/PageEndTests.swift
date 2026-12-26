import XCTest

/// Scrolls each page to its very end. The last thing on it must be above the tabs, or above the button that stays at the bottom.
final class PageEndTests: ReaderTest {
    private struct Page {
        let step: Int, name: String, last: String
        /// What stays in place at the bottom. Without one, the last thing only has to be on the screen.
        var floor: String?
        var more: [String] = []
    }

    private let pages = [
        Page(step: 11, name: "My stack", last: "Pride and Prejudice", floor: "Books"),
        Page(step: 11, name: "My stack as a loose pile", last: "Pride and Prejudice", floor: "Books", more: ["-stackStyle", "loosePile"]),
        Page(step: 11, name: "My stack as a bookshelf", last: "Pride and Prejudice", floor: "Books", more: ["-stackStyle", "bookshelf"]),
        Page(step: 15, name: "Want to read", last: "The Odyssey", floor: "Books"),
        Page(step: 13, name: "Year", last: "Dec", floor: "Books"),
        Page(step: 23, name: "December in books", last: "Share picture"),
        Page(step: 12, name: "A finished book", last: "Cover, stars and details", floor: "Read it again"),
        Page(step: 12, name: "A finished book, last button", last: "Delete this book"),
        Page(step: 16, name: "The price page", last: "Privacy"),
        Page(step: 18, name: "Goodreads", last: "Choose it here", floor: "Choose the file"),
        Page(step: 20, name: "Settings", last: "Delete all my books"),
        Page(step: 22, name: "Stack styles", last: "Unlimited gets a new style"),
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
            let end = scrollToTheEnd(page.last)
            let floor = page.floor.flatMap { lowest($0, \.minY) } ?? app.frame.maxY
            if let end {
                print("NOTE \(page.name): ends at \(Int(end)), room until \(Int(floor))")
                if end > floor + 1 || end <= 0 { found.append("AUDIT \(page.name): '\(page.last)' ends at \(Int(end)), but there is only room until \(Int(floor))") }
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
    private func scrollToTheEnd(_ last: String) -> CGFloat? {
        var before = lowest(last, \.maxY)
        for _ in 0..<20 {
            app.swipeUp()
            let now = lowest(last, \.maxY)
            if now != nil, now == before { break }
            before = now
        }
        return before
    }

    /// A book's title is also on its cover and its button. Only the lowest one counts.
    private func lowest(_ label: String, _ edge: KeyPath<CGRect, CGFloat>) -> CGFloat? {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", label)).allElementsBoundByIndex
            .map(\.frame).filter { !$0.isEmpty }.map { $0[keyPath: edge] }.max()
    }
}
