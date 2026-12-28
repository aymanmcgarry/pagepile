import XCTest

/// What is promised as free stays free with all 10 places taken, and nothing asks a subscriber for money.
final class FreeTests: ReaderTest {
    private func noPrice(_ after: String, file: StaticString = #filePath, line: UInt = #line) {
        for words in ["Keep stacking", "Bookstrata Unlimited", "a month"] {
            XCTAssertFalse(self.words(words).exists, "The price page came after: \(after)", file: file, line: line)
        }
    }

    private func openFull() {
        open(step: 11, ["-picturePrice", "YES"])
        see("9 finished, 10 of 10 free books used")
    }

    func testWantToReadTakesBooksAtTenOfTen() {
        openFull()
        tap("Add a book")
        type("wuthering", in: "Title or author")
        tap("Cover of Wuthering Heights")
        see("Always free, no limit")
        tap("Want to read")
        XCTAssertTrue(words("Always free, no limit").waitForNonExistence(timeout: patience), "The page about where it goes stays open")
        noPrice("a found book for later")
        tap("Add a book")
        tap("Type it in instead")
        type("A Room of Ones Own", in: "Title")
        tap("Next")
        tap("Want to read")
        XCTAssertTrue(words("Always free, no limit").waitForNonExistence(timeout: patience))
        noPrice("a typed book for later")
        tap("Want to read")
        see("5 waiting, 10 of 10 free books used")
        see("Cover of Wuthering Heights")
        see("Cover of A Room of Ones Own")
    }

    func testReadingOnFinishingAndReadingAgainAtTenOfTen() {
        openFull()
        tap("Cover of Moby Dick")
        tap("Forward 25 pages")
        tap("Save")
        see("Page 237 of 635")
        noPrice("a new page")
        tap("Cover of Moby Dick")
        tap("I finished it")
        tap("Add to my stack")
        see("10 finished, 10 of 10 free books used")
        noPrice("finishing")
        tap("Persuasion, ")
        tap("Read it again")
        see("Page 0 of 249")
        see("10 finished, 10 of 10 free books used")
        noPrice("reading it again")
    }

    func testNotesStarsAndDeletingAtTenOfTen() {
        openFull()
        tap("Dracula, ")
        tap("My note")
        let page = app.textViews["My note"]
        XCTAssertTrue(page.waitForExistence(timeout: patience))
        page.typeText("Lent by Ana")
        tap("Save")
        see("Lent by Ana")
        noPrice("a note")
        tap("Cover, stars and details")
        tap("3 stars")
        tap("Save")
        see("3 stars")
        noPrice("stars")
        tap("Delete this book")
        app.alerts.buttons["Delete"].firstMatch.tap()
        see("8 finished, 9 of 10 free books used")
        noPrice("deleting")
        // The place is free again.
        tap("Want to read")
        tap("Start Walden")
        see("2 waiting, 10 of 10 free books used")
        noPrice("a book on the free place")
    }

    func testTheYearAndEveryCopyAtTenOfTen() {
        openFull()
        tap("Year")
        see("9, of 12 books")
        tap("Share my year")
        tap("Share picture")
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15) || app.navigationBars["UIActivityContentView"].exists, "The year can't be shared")
        app.terminate()

        openFull()
        tap("Year")
        tap("Settings")
        for name in ["Save a copy", "Save a spreadsheet"] {
            tap("Back up my books")
            tap(name)
            XCTAssertTrue(app.fileSheet.waitForExistence(timeout: 20), "\(name) opens nothing")
            noPrice(name)
            app.leaveFileSheet()
            XCTAssertTrue(app.fileSheet.waitForNonExistence(timeout: 10), "\(name) can't be left")
            tap("Close")
        }
    }

    /// A subscriber sees no count, no cost and no price anywhere.
    func testASubscriberIsNeverAskedForMoney() {
        // Forgets a style that another test picked.
        openFresh()
        app.terminate()
        open(step: 21, ["-picturePrice", "YES"])
        see("2,000 finished")
        dontSee("free books")
        tap("Style")
        see("Newest")
        see("Part of Unlimited")
        dontSee("With Unlimited")
        dontSee("with Unlimited")
        tap("Use Bookshelf")
        XCTAssertTrue(words("Part of Unlimited").waitForNonExistence(timeout: patience), "The styles stay open after a choice")
        noPrice("a style")
        tap("Style")
        see("Bookshelf is in use")
        tap("Use Color bands")
        tap("Add a book")
        tap("Type it in instead")
        type("Walden", in: "Title")
        tap("Next")
        see("Always free, no limit")
        dontSee("Uses 1 of your 10")
        dontSee("free books used")
        tap("Finished it")
        tap("Add to my stack")
        see("2,001 finished")
        noPrice("book 2,001")
        tap("Walden, ")
        tap("Delete this book")
        see("Its dates and stars go too.")
        dontSee("It frees one")
        app.alerts.buttons["Delete"].firstMatch.tap()
        see("2,000 finished")
        tap("Year")
        dontSee("Unlimited")
        tap("December in books")
        see("Share picture")
        noPrice("a month")
        tap("Share picture")
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15) || app.navigationBars["UIActivityContentView"].exists, "The month can't be shared")
    }
}
