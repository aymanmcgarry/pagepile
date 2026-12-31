import XCTest

/// The smaller things a page does, each one checked for what it says or keeps.
final class DetailTests: ReaderTest {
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

    private func leaveForAnotherApp() {
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.state == .runningBackgroundSuspended)
        sleep(1)
    }

    /// Types in the first box of a question, then answers it.
    private func answer(_ text: String, with name: String = "Set", clear: Bool = false) {
        let box = app.alerts.textFields.firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 10))
        box.typeText((clear ? String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) : "") + text)
        app.alerts.buttons[name].firstMatch.tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 10))
    }

    // MARK: Kept without asking

    func testANoteIsKeptWhenTheAppIsLeftWhileTyping() {
        openFresh()
        typeIn("Emma")
        tap("Reading it now")
        tap("Cover of Emma", opening: "Book details")
        tap("Book details", opening: "My note")
        tap("My note")
        let page = app.textViews["My note"]
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        page.typeText("Lent by Ana")
        leaveForAnotherApp()
        reopen()
        tap("Cover of Emma", opening: "Book details")
        tap("Book details", opening: "My note")
        see("Lent by Ana")
        // The same when words are taken away.
        tap("My note")
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        page.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 7) + "for Bo")
        let left = page.value as? String ?? ""
        leaveForAnotherApp()
        reopen()
        tap("Cover of Emma", opening: "Book details")
        tap("Book details", opening: "My note")
        see(left)
    }

    func testAFormStartsEmptyAfterABookWasAdded() {
        openFresh()
        typeIn("Emma", pages: "474")
        tap("Want to read")
        tap("Add a book")
        tap("Type it in instead")
        for field in ["Title", "Pages (optional)"] {
            XCTAssertTrue(app.textFields[field].waitForExistence(timeout: 10))
            XCTAssertTrue(["", field].contains(app.textFields[field].value as? String), "\(field) still holds the last book")
        }
        settle(button("Next"), "enabled == false", "A book can be added without a title")
        type("12345678", in: "Pages (optional)")
        settle(app.textFields["Pages (optional)"], "value == '12345'", "More than five digits")
    }

    func testDatesCanBeChanged() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        let month = calendar.shortMonthSymbols[calendar.component(.month, from: calendar.date(byAdding: .month, value: -1, to: Date())!) - 1]
        openFresh()
        typeIn("Emma")
        tap("Finished it")
        pick(day: 15, monthBack: true)
        tap("Add to my stack")
        see("Emma, \(month) 15")
        reopen()
        tap("Emma, \(month) 15")
        pick(day: 12)
        reopen()
        see("Emma, \(month) 12")
    }

    /// Chooses a day in Apple's small calendar.
    private func pick(day: Int, monthBack: Bool = false) {
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        picker.tap()
        if monthBack {
            XCTAssertTrue(app.buttons["Previous Month"].waitForExistence(timeout: 10))
            app.buttons["Previous Month"].tap()
            sleep(1)
        }
        let one = app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".*[^0-9]\(day)")).allElementsBoundByIndex.first { $0.isHittable && $0.frame.width < 80 }
        XCTAssertNotNil(one, "No day \(day)")
        one?.tap()
        // Apple draws the chosen day a moment later.
        sleep(1)
        picture("a day chosen \(day)")
        if let one, one.exists, let shot = one.screenshot().image.cgImage {
            XCTAssertGreaterThan(Self.contrast(in: shot, graysOnly: false), 3, "The chosen day is hard to read")
        } else {
            XCTFail("The calendar closed too early to look at it")
        }
        let around = app.buttons["PopoverDismissRegion"].firstMatch
        if around.exists { around.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap() }
        sleep(1)
        if let shot = picker.screenshot().image.cgImage {
            XCTAssertGreaterThan(Self.contrast(in: shot, graysOnly: false), 3, "The date is hard to read")
        }
    }

    func testACoverPhotoIsKeptUntilItIsTakenAway() {
        openFresh()
        typeIn("Emma")
        tap("Want to read")
        tap("Want to read")
        tap("Cover of Emma")
        tap("Cover and details")
        XCTAssertTrue(button("Choose a photo").waitForExistence(timeout: 10))
        XCTAssertFalse(button("Take a photo of it").exists, "A simulator has no camera")
        // The same photo twice: after a change of mind it has to come in again.
        for time in 1...2 {
            tap("Choose a photo")
            let photos = app.images.matching(identifier: "PXGGridLayout-Info").firstMatch
            XCTAssertTrue(photos.waitForExistence(timeout: 30), "Apple's photo page didn't open")
            sleep(2)
            photos.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(button("Use a drawn cover").waitForExistence(timeout: 20), "The photo didn't come in, time \(time)")
            if time == 1 { tap("Use a drawn cover") }
        }
        XCTAssertFalse(app.buttons["Cover 2"].exists, "The colors are for drawn covers")
        tap("Save")
        picture("a photo as the cover")
        reopen()
        tap("Want to read")
        tap("Cover of Emma")
        tap("Cover and details")
        tap("Use a drawn cover")
        XCTAssertTrue(app.buttons["Cover 2"].waitForExistence(timeout: 10))
        tap("Save")
        reopen()
        tap("Want to read")
        tap("Cover of Emma")
        tap("Cover and details")
        XCTAssertTrue(button("Choose a photo").waitForExistence(timeout: 10), "The photo came back")
    }

    /// The whole way round: a copy is saved, everything is deleted, and the copy brings it back.
    func testASavedCopyBringsTheBooksBack() {
        openFresh()
        typeIn("Emma", pages: "474")
        tap("Reading it now")
        tap("Year")
        tap("Settings")
        tap("Back up my books")
        tap("Save a copy")
        app.saveTheFile()
        dontSee("didn’t save")
        tap("Close")
        let row = button("Delete all my books")
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        app.alerts.buttons["Delete"].firstMatch.tap()
        for _ in 0..<4 where !button("Back up my books").isHittable { app.swipeDown() }
        for answer in ["1 book is back.", "Every book in that copy is already here."] {
            tap("Back up my books")
            tap("Open a saved copy")
            chooseMyFile(until: answer)
            app.alerts.buttons["OK"].tap()
            tap("Close")
        }
        tap("Back")
        tap("Books")
        see("Page 0 of 474")
    }

    /// Our own spreadsheet has the columns of a Goodreads list, so it can stand in for one.
    func testAListIsReadFromAFile() {
        openFresh()
        typeIn("Emma", pages: "474")
        tap("Finished it")
        tap("Add to my stack")
        tap("Year")
        tap("Settings")
        tap("Back up my books")
        tap("Save a spreadsheet")
        app.saveTheFile()
        tap("Close")
        openFresh()
        tap("I have a Goodreads list")
        tap("Choose the file")
        chooseMyFile(until: "We found 1 book")
        tap("Bring it in")
        see("1 of 10 free books used")
        see("Emma")
    }

    /// The copy and the spreadsheet have the same name. Apple's page lets a finger choose only the kind the app asked for.
    private func chooseMyFile(until answer: String) {
        let files = app.cells.matching(NSPredicate(format: "label CONTAINS 'My books'"))
        // Apple's page can open on the newest files, which a new phone doesn't have, or on the list of places.
        for place in ["Browse", "On My iPhone", "Bookstrata"] where !files.firstMatch.waitForExistence(timeout: 6) {
            let way = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND (elementType == %d OR elementType == %d)", place, XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.cell.rawValue)).allElementsBoundByIndex.last { $0.isHittable }
            way?.tap()
        }
        XCTAssertTrue(files.firstMatch.waitForExistence(timeout: 10), "The file can't be found")
        sleep(1)
        for file in files.allElementsBoundByIndex where file.exists && file.isHittable {
            file.tap()
            if words(answer).waitForExistence(timeout: 5) { return }
        }
        see(answer)
    }

    // MARK: What a page says and offers

    func testABookWithoutPages() {
        openFresh()
        typeIn("Emma")
        tap("Reading it now")
        see("Finish it and it lands here")
        XCTAssertFalse(button("Style").exists, "There is no stack to style yet")
        tap("Year")
        see("Tap to change your goal")
        XCTAssertFalse(button("Share my year").exists, "There is nothing to share yet")
        tap("Books")
        tap("Cover of Emma")
        XCTAssertFalse(button("Same place in another copy").exists, "There is no length to compare with")
        tap("Page 0")
        answer("120")
        tap("Page 120")
        answer("7", with: "Cancel")
        see("Page 120")
        tap("Save")
        see("Page 120")
        dontSee("Finished.")
        tap("Cover of Emma")
        tap("Book details")
        tap("Pages")
        type("474", in: "Pages (optional)")
        tap("Save")
        see("474")
        tap("Close")
        see("Page 120 of 474")
        XCTAssertTrue(button("Same place in another copy").exists)
    }

    func testDeletingNamesWhatTheBookHas() {
        openFresh()
        typeIn("Emma")
        tap("Reading it now")
        tap("Cover of Emma")
        tap("Book details")
        see("Reading now")
        tap("Delete this book")
        see("This can’t be undone. It frees one of your 10 books.")
        dontSee("go too")
        dontSee("goes too")
        app.alerts.buttons["Cancel"].firstMatch.tap()
        tap("My note")
        XCTAssertTrue(app.textViews["My note"].waitForExistence(timeout: 10))
        app.textViews["My note"].typeText("Lent by Ana")
        tap("Save")
        tap("Delete this book")
        see("Its note goes too. This can’t be undone. It frees one of your 10 books.")
        app.alerts.buttons["Delete"].firstMatch.tap()
        // The page underneath was about the same book, so it closes too.
        see("Your stack starts with one book")
        app.terminate()
        open(step: 11)
        tap("Dracula, ")
        tap("Delete this book")
        see("Its dates and stars go too. This can’t be undone. It frees one of your 10 books.")
    }

    func testStarsCanBeTakenAway() {
        open(step: 12)
        see("4 stars")
        tap("Cover, stars and details")
        app.buttons["4 stars"].firstMatch.tap()
        XCTAssertFalse(app.buttons["4 stars"].firstMatch.isSelected)
        tap("Save")
        see("Read it again")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == '4 stars'")).firstMatch.waitForNonExistence(timeout: 10), "The stars stay")
    }

    func testWhatWasSearchedGoesIntoTheForm() {
        openFresh()
        tap("Add your first book")
        type("Zzqx", in: "Title or author")
        see("Not in our list. Type it in")
        tap("Not in our list")
        XCTAssertTrue(app.textFields["Title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["Title"].value as? String, "Zzqx")
        dontSee("That barcode")
        tap("Back")
        tap("Clear")
        type("pride and prej", in: "Title or author")
        see("Can’t find it? Type it in")
        see("Cover of Pride and Prejudice")
    }

    /// A number the camera read that the list doesn't know.
    func testAnUnknownBarcodeAsksForTheTitle() {
        open(step: 30)
        see("That barcode isn’t in our list yet.")
        XCTAssertTrue(["", "Title"].contains(app.textFields["Title"].value as? String), "The number stands in the title")
        type("Emma", in: "Title")
        tap("Next")
        see("Add this book")
        see("Cover of Emma")
    }

    func testLengthsOfOtherCopiesCanBeCorrected() {
        open(step: 26)
        see("Page 64")
        tap("of 232 pages")
        answer("9", with: "Cancel")
        see("Page 64")
        tap("of 232 pages")
        answer("0")
        see("of 232 pages")
        tap("of 232 pages")
        answer("864")
        see("Page 240")
        see("of 864 pages")
        tap("11h 35m long")
        answer("20")
        see("20h long")
        // An empty answer goes nowhere.
        app.buttons["further-ereader"].tap()
        see("How far are you in it?")
        app.alerts.buttons["Set"].tap()
        see("You’re on page 120 of 432.")
        app.buttons["further-audiobook"].tap()
        app.alerts.buttons["Set"].tap()
        see("You’re on page 120 of 432.")
    }

    func testAGoalCanBeLeftAsItIs() {
        open(step: 13)
        tap("9, of 12 books")
        answer("50", with: "Cancel", clear: true)
        see("of 12 books")
        tap("9, of 12 books")
        answer("0", clear: true)
        see("of 12 books")
    }

    func testSettingsNameTheStyleAndOpenTheWebPages() {
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        for row in ["Terms", "Send feedback"] {
            open(step: 20, ["-stackStyle", "bands"])
            XCTAssertTrue(button("Stack styles").waitForExistence(timeout: 10))
            XCTAssertEqual(button("Stack styles").label, "Stack styles, Color bands")
            let found = button(row)
            for _ in 0..<4 where !found.isHittable { app.swipeUp() }
            // Without an email app, writing to us opens the help page.
            found.tap()
            XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), "\(row) opens nothing")
            safari.terminate()
            app.terminate()
        }
        // The terms on the price page too.
        open(step: 16, ["-picturePrice", "YES"])
        XCTAssertTrue(button("Terms").waitForExistence(timeout: 10))
        for _ in 0..<4 where !button("Terms").isHittable { app.swipeUp() }
        button("Terms").tap()
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 20), "Terms on the price page opens nothing")
        safari.terminate()
    }

    /// On iOS 27 Apple's page for a plan sometimes stays away. Cancelling must still be possible.
    func testThePlanCanBeManagedWhenApplesPageStaysAway() {
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        let row = button("Manage subscription")
        func openSettings(_ how: String) {
            open(step: 20, ["-planPage", how])
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        }
        openSettings("stays away")
        row.tap()
        XCTAssertFalse(safari.wait(for: .runningForeground, timeout: 5), "One tap waits for Apple's page")
        row.tap()
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 60), "The second tap opens nothing")
        safari.terminate()
        app.terminate()
        openSettings("fails")
        row.tap()
        XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 60), "A failure opens nothing")
        safari.terminate()
    }
}
