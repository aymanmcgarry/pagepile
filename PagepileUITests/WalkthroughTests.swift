import XCTest

/// The free part of the app, used the way a reader uses it.
final class WalkthroughTests: ReaderTest {
    private func typeInFirstBook(_ title: String, pages: String = "") {
        tap("Add your first book")
        tap("Type it in instead")
        type(title, in: "Title")
        if !pages.isEmpty { type(pages, in: "Pages (optional)") }
        tap("Next")
    }

    func testFirstBookFromTypingToTheStack() {
        openFresh()
        typeInFirstBook("A Room of Ones Own", pages: "40")
        see("0 of 10 free books used")
        tap("Reading it now")
        see("1 of 10 free books used")
        see("Page 0 of 40")

        tap("Cover of A Room")
        tap("Forward 25 pages")
        tap("Save")
        see("Page 25 of 40")

        // Saved for real: it is still there after the app is closed.
        app.terminate()
        open([])
        see("Page 25 of 40")

        // Going back keeps the page too, so an update is two taps.
        tap("Cover of A Room")
        tap("Forward 10 pages")
        tap("Back")
        see("Page 35 of 40")

        tap("Cover of A Room")
        tap("Forward 10 pages")
        tap("Save")
        see("Finished.")
        tap("4 stars")
        tap("Add to my stack")
        see("1 finished, 1 of 10 free books used")
        tap("A Room of Ones Own")
        see("4 stars")
        tap("Read it again")
        see("Page 0 of 40")
        see("1 finished, 1 of 10 free books used")
        tap("A Room of Ones Own, ")
        tap("Delete this book")
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 10))
        app.buttons["Delete"].firstMatch.tap()
        see("Your stack starts with one book")
        see("0 of 10 free books used")
    }

    func testDoubleTapAddsOneBook() {
        openFresh()
        typeInFirstBook("Emma")
        let choice = button("Reading it now")
        XCTAssertTrue(choice.waitForExistence(timeout: 10))
        choice.doubleTap()
        see("1 of 10 free books used")
    }

    func testOddTitlesAreKeptWhole() {
        for title in ["📚 Ünïcode & “quotes” 本", "كتاب الف ليلة وليلة", String(repeating: "A very long title ", count: 12)] {
            openFresh()
            typeInFirstBook(title)
            tap("Reading it now")
            see(title.trimmingCharacters(in: .whitespaces))
            picture("odd title")
            app.terminate()
        }
    }

    func testSearchFindsAWellKnownBook() {
        openFresh()
        tap("Add your first book")
        type("pride and prej", in: "Title or author")
        tap("Cover of Pride and Prejudice")
        see("Jane Austen")
        tap("Want to read")
        see("Your stack starts with one book")
        tap("Want to read")
        see("1 waiting, 0 of 10 free books used")
        // The same book is noticed instead of being saved twice without a word.
        tap("Add a book")
        type("pride and prej", in: "Title or author")
        tap("Cover of Pride and Prejudice")
        see("already on your want-to-read list")
    }

    func testRefusingTheCameraStillLeadsToABook() {
        app.resetAuthorizationStatus(for: .camera)
        openFresh()
        tap("Add your first book")
        tap("Scan barcode")
        see("The camera reads the number")
        tap("Continue")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let refuse = system.alerts.buttons.element(boundBy: 0)
        XCTAssertTrue(refuse.waitForExistence(timeout: 10))
        refuse.tap()
        see("No camera, no problem")
        XCTAssertTrue(button("Open iPhone Settings").exists)
        tap("Search for a book")
        XCTAssertTrue(app.textFields["Title or author"].waitForExistence(timeout: 10))
    }

    func testGoalCanBeChanged() {
        open(step: 13)
        tap("9, of 12 books")
        let box = app.alerts.textFields.firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 10))
        box.tap()
        box.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "20")
        app.alerts.buttons["Set"].tap()
        see("of 20 books")
    }

    func testEverySettingOpensAndCloses() {
        open(step: 20)
        see("Unlimited is on")
        for (row, words) in [("Back up my books", "Your iPhone’s backup"), ("Privacy", "Your books stay on your iPhone"), ("Get help", "My book isn’t in the list")] {
            tap(row)
            see(words)
            tap("Close")
        }
        tap("Import from Goodreads")
        see("Bring your whole list")
        tap("Back")
        tap("Stack styles")
        see("Unlimited gets a new style every month, in an app update.")
        tap("Close")
        see("Renews Mar 10, 2027.")
        see("Unlimited is on")
    }

    func testShareTurnsTitlesOff() {
        open(step: 14)
        let titles = app.switches.firstMatch
        XCTAssertTrue(titles.waitForExistence(timeout: 10))
        titles.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        XCTAssertEqual(titles.value as? String, "0")
        tap("Share picture")
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15) || app.navigationBars["UIActivityContentView"].exists)
    }

    func testFreeImportBringsTheNewestTen() {
        open(step: 19)
        see("We found 143 books")
        see("128")
        see("15")
    }

    func testAnotherCountrysDatesAndNumbers() {
        for place in [["-AppleLocale", "de_DE"], ["-AppleLocale", "th_TH@calendar=buddhist"], ["-AppleLocale", "en_GB", "-AppleICUForce24HourTime", "YES"]] {
            open(step: 13, place)
            see("2026")
            see("of 12 books")
            tap("Books")
            see("Pride and Prejudice")
            picture("place \(place[1])")
            app.terminate()
        }
    }

    func testAVeryFullLibraryOpensQuickly() {
        let start = Date()
        open(step: 21)
        see("2000 finished")
        XCTAssertLessThan(Date().timeIntervalSince(start), 12, "Includes the simulator starting the app")
        for _ in 0..<6 { app.swipeUp(velocity: .fast) }
        tap("Year")
        see("100")
    }
}
