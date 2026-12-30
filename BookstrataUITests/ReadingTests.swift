import XCTest

/// What each button does with a book, checked again after the app was closed.
final class ReadingTests: ReaderTest {
    /// A book of its own on the page that asks where it goes.
    private func typeIn(_ title: String, pages: String = "", from start: String = "Add your first book") {
        tap(start)
        tap("Type it in instead")
        type(title, in: "Title")
        if !pages.isEmpty { type(pages, in: "Pages (optional)") }
        tap("Next")
    }

    private func reopen() {
        app.terminate()
        open()
    }

    private func setThePage(_ page: String) {
        tap("Page ")
        let box = app.alerts.textFields.firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 10))
        box.typeText(page)
        app.alerts.buttons["Set"].tap()
    }

    /// A page typed too far is corrected the same way as reading on: with Back, with Save, or by leaving the app.
    func testAPageCanBeCorrectedDownward() {
        openFresh()
        typeIn("Emma", pages: "474")
        tap("Reading it now")
        tap("Cover of Emma")
        setThePage("50")
        tap("Save")
        see("Page 50 of 474")

        tap("Cover of Emma")
        tap("Back 10 pages")
        see("Page 40 of 474")
        tap("Back")
        see("Update")
        see("Page 40 of 474")
        reopen()
        see("Page 40 of 474")

        tap("Cover of Emma")
        tap("Back 10 pages")
        tap("Save")
        see("Page 30 of 474")
        reopen()
        see("Page 30 of 474")

        tap("Cover of Emma")
        tap("Back 10 pages")
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.state == .runningBackgroundSuspended)
        sleep(1)
        reopen()
        see("Page 20 of 474")
    }

    func testThePageStaysInsideTheBook() {
        openFresh()
        typeIn("Emma", pages: "30")
        tap("Reading it now")
        tap("Cover of Emma")
        tap("Back 10 pages")
        see("Page 0 of 30")
        tap("Forward 1 page")
        see("Page 1 of 30")
        tap("Forward 25 pages")
        see("Page 26 of 30")
        tap("Forward 10 pages")
        see("Page 30 of 30")
        tap("Back 10 pages")
        see("Page 20 of 30")
        setThePage("999")
        see("Page 30 of 30")
        tap("Back 10 pages")

        // Closing the page about finishing finishes nothing.
        tap("I finished it")
        see("Finished.")
        tap("Close")
        see("Page 20 of 30")
        tap("Back")
        see("Update")
        see("Page 20 of 30")
        tap("Cover of Emma")
        tap("I finished it")
        tap("Add to my stack")
        see("1 finished, 1 of 10 free books used")
        reopen()
        see("1 finished, 1 of 10 free books used")
    }

    func testReadingABookAgainKeepsBothTimesAndTakesNoPlace() {
        openFresh()
        typeIn("Emma", pages: "474")
        tap("Finished it")
        tap("5 stars")
        tap("Add to my stack")
        tap("Emma, ")
        tap("Read it again")
        see("Page 0 of 474")
        tap("Cover of Emma")
        tap("I finished it")
        tap("2 stars")
        tap("Add to my stack")
        see("2 finished, 1 of 10 free books used")
        reopen()
        see("2 finished, 1 of 10 free books used")
        tap("Emma, ")
        see("Read 2 times")
        see("2 stars")
    }

    func testEachPlaceForABookSaysWhatItCostsAndNoticesABookTwice() {
        openFresh()
        typeIn("Emma")
        see("Uses 1 of your 10 free books")
        see("Always free, no limit")
        tap("Want to read")
        // Nothing was used, and the list is behind its button.
        tap("Want to read")
        see("1 waiting, 0 of 10 free books used")
        // Tapping Books leaves the list.
        tap("Books")
        see("Your stack starts with one book")

        // From the list to reading, in one tap.
        tap("Want to read")
        tap("Start Emma")
        see("Nothing waiting")
        see("1 of 10 free books used")
        tap("My stack")
        see("Page 0")
        tap("Cover of Emma")
        tap("Book details")
        see("Started")
        dontSee("Add a date")
        reopen()

        typeIn("Emma", from: "Add a book")
        see("You’re already reading this one.")
        tap("Back")
        tap("Back")
        tap("Close")
        typeIn("Walden", from: "Add a book")
        dontSee("already")
        tap("Finished it")
        tap("Add to my stack")
        see("1 finished, 2 of 10 free books used")
        typeIn("Walden", from: "Add a book")
        see("This one is already in your stack.")
    }

    func testABookAddedAsReadingStartsToday() {
        openFresh()
        typeIn("Emma")
        tap("Reading it now")
        tap("Cover of Emma")
        tap("Book details")
        see("Started")
        dontSee("Add a date")
        reopen()
        tap("Cover of Emma")
        tap("Book details")
        see("Started")
        dontSee("Add a date")
    }

    func testStartingFromABooksOwnPage() {
        openFresh()
        typeIn("Emma")
        tap("Want to read")
        tap("Want to read")
        tap("Cover of Emma")
        tap("Start reading")
        see("Nothing waiting")
        reopen()
        see("Reading now")
        see("1 of 10 free books used")
    }

    func testDeletingSaysWhatGoesWithTheBook() {
        open(step: 12)
        tap("Delete this book")
        see("Its dates, stars and note go too. This can’t be undone. It frees one of your 10 books.")
        app.terminate()
        open(step: 15)
        tap("Cover of The Odyssey")
        tap("Delete this book")
        see("This can’t be undone.")
        dontSee("It frees one")
        dontSee("stars")
        app.alerts.buttons["Delete"].firstMatch.tap()
        see("2 waiting, 10 of 10 free books used")
    }

    func testAnEditCanBeLeftAndNeedsATitle() {
        open(step: 12)
        tap("Cover, stars and details")
        let title = app.textFields["Title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        title.tap()
        title.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 8))
        settle(button("Save"), "enabled == false", "A book can be saved without a title: '\(title.value ?? "")'")
        title.typeText("Something else")
        settle(button("Save"), "enabled == true", "A book with a title can't be saved")
        app.buttons["1 star"].tap()
        tap("Close")
        see("Cover of Emma")
        see("4 stars")
        dontSee("Something else")
    }

    func testSearchingMyBooks() {
        open(step: 11)
        tap("Search my books")
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: patience), "The keyboard doesn't open by itself")
        for (text, title, note) in [("moby", "Moby Dick", "Reading, page 212"), ("WALD", "Walden", "Want to read"), ("bronte", "Jane Eyre", "Finished May 9")] {
            type(text, in: "Title or author")
            see("Cover of \(title)")
            see(note)
            // The stack is still there underneath, so look for the row of the search.
            dontSee("Cover of Dubliners")
            tap("Clear")
        }
        type("an", in: "Title or author")
        see("Cover of Persuasion")
        rowsStandApart()
        tap("Clear")
        type("zzz", in: "Title or author")
        see("None of your books match.")
        tap("Clear")
        // A book being read opens on its page, the others on their details.
        type("moby", in: "Title or author")
        tap("Cover of Moby Dick")
        see("Page 212 of 635")
        tap("Back")
        tap("Clear")
        type("emma", in: "Title or author")
        tap("Cover of Emma")
        see("Read it again")
    }

    /// The card says what the month's own books can say, and compares only with a month that had books.
    func testWhatAMonthSays() {
        open(step: 23)
        for (month, words) in [
            ("December", "4 books, 1,891 pages. Loved most, Middlemarch. Longest, Middlemarch, 880 pages"),
            ("November", "1 book, 249 pages. Next to October, The same number"),
            ("May", "2 books, 724 pages. Longest, Jane Eyre, 532 pages. Next to April, 1 book more"),
            ("January", "1 book, 432 pages"),
        ] {
            if month != "December" {
                tap("Month")
                tap("\(month) 2026")
            }
            let card = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "\(month) 2026: ")).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 10), "No card for \(month)")
            XCTAssertEqual(card.label, "\(month) 2026: \(words)")
        }
    }

    func testAYearAndItsMonths() {
        open(step: 13)
        see("9, of 12 books")
        see("3,024 pages, 336 a book")
        for (month, books) in [("Jan", "Pride and Prejudice"), ("Feb", "No books"), ("May", "Jane Eyre, The Invisible Man"), ("Dec", "No books")] {
            let row = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", month)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10), "No \(month)")
            XCTAssertEqual(row.value as? String, books, month)
        }
        app.terminate()

        open(step: 21)
        tap("Year")
        see("100, of 12 books")
        tap("Year 2026")
        tap("2010")
        XCTAssertTrue(button("Year 2010").waitForExistence(timeout: 10))
        see("100, of 12 books")
    }

    func testTheGoalOnlyTakesANumberAboveZero() {
        open(step: 20)
        for (typed, kept) in [("0", "12"), ("30", "30")] {
            tap("Books a year")
            let box = app.alerts.textFields.firstMatch
            XCTAssertTrue(box.waitForExistence(timeout: 10))
            box.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + typed)
            app.alerts.buttons["Set"].tap()
            XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 10))
            XCTAssertEqual(button("Books a year").label, "Books a year, \(kept)")
        }
    }

    /// The switch stays as it was left. iPhone asks for permission only the first time on a phone.
    func testTheReminderStaysOnAndStaysOff() throws {
        let row = app.switches["Reading reminder"]
        func openSettings() {
            open(step: 20)
            XCTAssertTrue(row.waitForExistence(timeout: 10))
        }
        func flip() { row.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap() }
        func settle(on value: String) { self.settle(row, "value == '\(value)'", "The switch isn't \(value)") }
        openSettings()
        if row.value as? String == "1" { flip(); settle(on: "0") }
        flip()
        if app.alerts["One reminder a day"].waitForExistence(timeout: 5) {
            see("Your iPhone will show “Time to read” at 9:00")
            app.alerts.buttons["Continue"].tap()
            let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
            XCTAssertTrue(allow.waitForExistence(timeout: 10))
            allow.tap()
            // The iOS 27 simulator refuses reminders after Allow was pressed ("Source is not authorized"). A real iPhone has to show it.
            if words("Notifications are off for this app").waitForExistence(timeout: 5), ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 27 {
                throw XCTSkip("NOTE the simulator refused the reminder")
            }
        }
        settle(on: "1")
        see("Time")
        app.terminate()
        openSettings()
        settle(on: "1")
        flip()
        settle(on: "0")
        app.terminate()
        openSettings()
        settle(on: "0")
        XCTAssertFalse(app.datePickers.firstMatch.exists)
    }

    /// Nothing is saved over a file that can't be read, and the reader is told what to do.
    func testAFileThatCannotBeReadIsExplained() {
        open(["-startOver", "YES", "-damaged", "YES"])
        see("Your books didn’t open")
        see("Nothing has been deleted.")
        XCTAssertTrue(button("Open a saved copy").exists)
        dontSee("Add your first book")
        tap("Delete all my books")
        app.alerts.buttons["Delete"].firstMatch.tap()
        XCTAssertTrue(words("Your books didn’t open").waitForNonExistence(timeout: 10))
        typeIn("Emma")
        tap("Reading it now")
        reopen()
        see("Reading now")
    }
}
