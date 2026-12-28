import XCTest

/// Pictures of the pages that no numbered step shows, filled in. Tools/uat.sh compares them with the ones a person has looked at.
final class BehindTests: ReaderTest {
    private func take(_ name: String, step: Int, _ more: [String] = [], _ go: () -> Void = {}) {
        open(step: step, ["-picturePrice", "YES"] + more)
        XCTAssertTrue(app.staticTexts.firstMatch.waitForExistence(timeout: 10), "\(name) is empty")
        go()
        // Let the page finish sliding in, and the scroll bar fade.
        sleep(3)
        picture("behind \(name)")
        app.terminate()
    }

    private func find(_ text: String) {
        // Return puts the keyboard and its blinking line away.
        type(text + "\n", in: "Title or author")
    }

    func testBooksAndLists() {
        take("search my books", step: 11) { tap("Search my books"); find("an"); see("Cover of Persuasion") }
        take("search finds nothing", step: 11) { tap("Search my books"); find("zzz"); see("None of your books match.") }
        take("search to add", step: 11) { tap("Add a book"); find("jane austen"); see("Cover of Emma") }
        take("already in the stack", step: 11) { tap("Add a book"); find("emma"); tap("Cover of Emma"); see("already in your stack") }
        take("second reading", step: 11) { tap("Emma, "); tap("Read it again"); see("Page 0 of 474") }
        take("a waiting book", step: 15) { tap("Cover of The Odyssey"); see("Start reading") }
        take("a book being read", step: 9) { tap("Book details"); see("Started") }
        take("empty list", step: 8) { tap("Want to read"); see("Nothing waiting") }
        take("unknown barcode", step: 30)
    }

    func testFormsAndSettings() {
        take("edit", step: 12) { tap("Cover, stars and details"); see("Author (optional)") }
        take("edit, lower", step: 12) { tap("Cover, stars and details"); app.swipeUp() }
        take("note", step: 12) { tap("My note"); XCTAssertTrue(app.textViews["My note"].waitForExistence(timeout: 10)) }
        take("empty note", step: 9) { tap("Book details"); tap("My note"); XCTAssertTrue(app.textViews["My note"].waitForExistence(timeout: 10)) }
        take("share without titles", step: 14) { app.switches.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap() }
        take("other copies, lower", step: 26) { app.swipeUp(); app.swipeUp() }
        take("settings, lower", step: 20) { app.swipeUp(); app.swipeUp() }
        for page in ["Back up my books", "Privacy", "Get help", "Import from Goodreads"] { take(page.lowercased(), step: 20) { tap(page) } }
    }

    /// The price page and the thank-you for everything that can be waiting.
    func testThePricePages() {
        for waiting in ["style", "month", "first", "finished"] {
            take("price, \(waiting)", step: 16, ["-waiting", waiting])
            take("thanks, \(waiting)", step: 17, ["-waiting", waiting])
        }
    }
}
