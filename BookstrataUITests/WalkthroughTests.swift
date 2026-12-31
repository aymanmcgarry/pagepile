import XCTest

/// The free part of the app, used the way a reader uses it.
final class WalkthroughTests: ReaderTest {
    func typeInFirstBook(_ title: String, pages: String = "") {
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

        // Going back keeps the page too, so Save can be skipped.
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
        app.buttons["Cancel"].firstMatch.tap()
        see("4 stars")
        tap("Delete this book")
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 10))
        app.buttons["Delete"].firstMatch.tap()
        see("Your stack starts with one book")
        see("0 of 10 free books used")
    }

    /// From page 40 to 212 in one go, instead of seven taps on +25.
    func testAFarPageCanBeTyped() {
        openFresh()
        typeInFirstBook("Emma", pages: "474")
        tap("Reading it now")
        tap("Cover of Emma")
        tap("Page 0 of 474")
        see("What page are you on?")
        app.alerts.textFields.firstMatch.typeText("212")
        seeWhatIsTyped()
        picture("typed in a question")
        app.alerts.buttons["Set"].tap()
        see("Page 212 of 474")
        picture("typed page")
        tap("Save")
        see("Page 212 of 474")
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
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: patience), "The keyboard doesn't open by itself")
        type("pride and prej", in: "Title or author")
        tap("Cover of Pride and Prejudice")
        see("Always free, no limit")
        // The words by themselves, not in a line of the list underneath.
        let length = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]+ pages")).firstMatch
        XCTAssertTrue(length.exists, "The length is missing")
        // The drawn cover names the author too, so only the one right above the length counts.
        XCTAssertTrue(app.staticTexts.matching(identifier: "Jane Austen").allElementsBoundByIndex.contains { abs($0.frame.minX - length.frame.minX) < 2 && $0.frame.maxY <= length.frame.minY + 2 }, "The author is missing")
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
        sleep(2)
        seeWhatIsTyped()
        picture("goal")
        XCTAssertEqual(box.value as? String, "12", "The box does not show the goal")
        box.tap()
        box.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "20")
        app.alerts.buttons["Set"].tap()
        see("of 20 books")
    }

    func testTheGoalIsKeptAfterTheAppCloses() {
        openFresh()
        typeInFirstBook("Emma")
        tap("Reading it now")
        tap("Year")
        tap("0, of 12 books")
        let box = app.alerts.textFields.firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 10))
        box.tap()
        box.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "20")
        app.alerts.buttons["Set"].tap()
        see("of 20 books")
        app.terminate()
        open()
        tap("Year")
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
        tap("Back up my books")
        XCTAssertTrue(button("Save a spreadsheet").waitForExistence(timeout: 10))
        tap("Close")
        XCTAssertTrue(button("Send feedback").exists)
        tap("Import from Goodreads")
        see("Bring your whole list")
        tap("Back")
        tap("Stack styles")
        see("Unlimited gets a new style every month, in an app update.")
        tap("Close")
        see("Renews Mar 10, 2027.")
        see("Unlimited is on")
    }

    /// Books and Year keep their place, and Books again goes from the list back to the stack.
    func testTheTwoTabs() {
        open(step: 11)
        see("9 finished")
        XCTAssertTrue(app.buttons["Books"].isSelected)
        XCTAssertFalse(app.buttons["Year"].isSelected)
        XCTAssertTrue(button("Style").exists, "The stack can't be styled")
        tap("Want to read")
        see("3 waiting")
        let row = button("Cover of The Odyssey").label
        // The drawn cover names the author too.
        XCTAssertTrue(row.components(separatedBy: "Homer").count > 2 && row.contains("541 pages"), "The list says only \(row)")
        tap("Search my books")
        type("moby", in: "Title or author")
        see("Reading, page 212")
        tap("Close")
        XCTAssertTrue(words("Reading, page 212").waitForNonExistence(timeout: patience), "The search stays open")
        tap("Year")
        see("of 12 books")
        XCTAssertTrue(app.buttons["Year"].isSelected)
        tap("Books")
        see("3 waiting")
        tap("Books")
        see("9 finished")
        dontSee("3 waiting")
    }

    /// With the largest letters the price scrolls along with the page.
    func testBooksFoundAtTheLargestLetters() {
        open(step: 19, ["-picturePrice", "YES", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        see("We found 143")
        let later = button("Bring my newest 10")
        for _ in 0..<8 where !(later.exists && later.isHittable) { app.swipeUp() }
        XCTAssertTrue(later.exists && later.isHittable, "The way on is missing")
    }

    func testShareTurnsTitlesOff() {
        open(step: 14)
        let titles = app.switches.firstMatch
        XCTAssertTrue(titles.waitForExistence(timeout: 10))
        // The picture is being drawn until then.
        settle(button("Share picture"), "enabled == true", "The picture is never ready")
        let knob = titles.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5))
        knob.tap()
        sleep(3)
        if titles.value as? String == "1" { print("NOTE the first tap on the switch did nothing"); wholeScreen("tap lost on the switch"); knob.tap() }
        settle(titles, "value == '0'", "The titles stay on")
        tap("Share picture")
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15) || app.navigationBars["UIActivityContentView"].exists)
    }

    /// The free button brings in what fits and not one book more, also when some of the 10 places are taken.
    func testTheFreeImportBringsOnlyWhatFits() {
        let lists: [(step: Int, button: String, stack: String, waiting: String)] = [
            (19, "Bring my newest 10 and want to read, free", "10 finished, 10 of 10 free books used", "15 waiting, 10 of 10 free books used"),
            (27, "Bring my newest 6 and want to read, free", "9 finished, 10 of 10 free books used", "15 waiting, 10 of 10 free books used"),
            (28, "Bring all 11", "9 finished, 9 of 10 free books used", "2 waiting, 9 of 10 free books used"),
        ]
        for list in lists {
            open(step: list.step)
            see(list.step == 28 ? "We found 11 books" : "We found 143 books")
            see(list.step == 28 ? "9, read or reading" : "128, read or reading")
            if list.step == 27 { see("Left out: 3 on shelves you made yourself.") }
            if list.step == 28 { dontSee("Unlimited") }
            tap(list.button)
            see(list.stack)
            tap("Want to read")
            see(list.waiting)
            app.terminate()
        }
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
        see("2,000 finished")
        XCTAssertLessThan(Date().timeIntervalSince(start), 12, "Includes the simulator starting the app")
        for _ in 0..<6 { app.swipeUp(velocity: .fast) }
        tap("Year")
        see("100")
    }

    // MARK: First use, and what can interrupt it

    /// The goal for a new person is 2 minutes from first opening to a book on the stack. A robot is quicker, so this only proves there is room.
    func testTheFirstBookIsOnTheStackWellWithinTwoMinutes() {
        openFresh()
        let start = Date()
        tap("Add your first book")
        type("pride and prej", in: "Title or author")
        tap("Cover of Pride and Prejudice")
        tap("Finished it")
        tap("Add to my stack")
        see("1 finished, 1 of 10 free books used")
        let seconds = Date().timeIntervalSince(start)
        print("FIRST USE \(Int(seconds)) seconds")
        XCTAssertLessThan(seconds, 60)
    }

    func testLeavingForAPhoneCallKeepsThePage() {
        openFresh()
        typeInFirstBook("Emma")
        tap("Reading it now")
        tap("Cover of Emma")
        tap("Forward 25 pages")
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.state == .runningBackgroundSuspended)
        sleep(1)
        app.terminate()
        open()
        see("Page 25")
    }

    func testAHalfTypedBookSurvivesTheAppClosing() {
        openFresh()
        tap("Add your first book")
        tap("Type it in instead")
        type("Dubliners", in: "Title")
        type("James Joyce", in: "Author (optional)")
        app.terminate()
        open()
        tap("Add your first book")
        tap("Type it in instead")
        XCTAssertTrue(app.textFields["Title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["Title"].value as? String, "Dubliners")
        XCTAssertEqual(app.textFields["Author (optional)"].value as? String, "James Joyce")
        // Leaving on purpose lets it go.
        tap("Back")
        tap("Type it in instead")
        XCTAssertTrue(app.textFields["Title"].waitForExistence(timeout: 10))
        XCTAssertNotEqual(app.textFields["Title"].value as? String, "Dubliners")
    }

    private func fill(_ field: String, _ text: String) {
        let box = app.alerts.textFields[field]
        XCTAssertTrue(box.waitForExistence(timeout: 10), "No box \(field)")
        box.tap()
        box.typeText(text)
    }

    func testTheSamePlaceIsFoundInEveryCopyAndBack() {
        openFresh()
        typeInFirstBook("Pride and Prejudice", pages: "400")
        tap("Reading it now")
        tap("Cover of Pride")
        for _ in 0..<4 { tap("Forward 25 pages") }
        tap("Same place in another copy")
        see("You’re on page 100 of 400.")
        see("25%")
        tap("How many pages does it have?")
        fill("Pages", "200")
        seeWhatIsTyped()
        picture("typed pages of another copy")
        app.alerts.buttons["Set"].tap()
        see("Page 50")
        tap("How long is it?")
        fill("Hours", "10")
        fill("Minutes", "0")
        seeWhatIsTyped()
        picture("typed hours and minutes")
        app.alerts.buttons["Set"].tap()
        see("2h 30m")
        picture("same place in every copy")
        // The page is not closed in between, so what was typed for the length must be gone.
        app.buttons["further-audiobook"].tap()
        XCTAssertTrue(app.alerts.textFields["Minutes"].waitForExistence(timeout: 10))
        XCTAssertTrue(["", "Minutes"].contains(app.alerts.textFields["Minutes"].value as? String), "The minutes from before are still there")
        app.alerts.buttons["Cancel"].tap()
        tap("Close")
        XCTAssertTrue(words("You’re on page 100 of 400.").waitForNonExistence(timeout: patience), "The page stays open")
        tap("Same place in another copy")

        // Listen on, then come back to paper.
        app.buttons["further-audiobook"].tap()
        XCTAssertTrue(app.alerts.textFields["Minutes"].waitForExistence(timeout: 10))
        fill("Hours", "7")
        fill("Minutes", "30")
        app.alerts.buttons["Set"].tap()
        see("Page 300 of 400")
        XCTAssertTrue(words("Here is the same place").waitForNonExistence(timeout: patience), "The page stays open")
        tap("Same place in another copy")

        // Read on with the e-reader, then come back to paper.
        app.buttons["further-ereader"].tap()
        fill("Percent", "50")
        seeWhatIsTyped()
        app.alerts.buttons["Set"].tap()
        see("Page 200 of 400")

        // Going on with the other paper copy.
        tap("Same place in another copy")
        tap("Read this copy now")
        see("Page 100 of 200")
        tap("Save")
        see("Page 100 of 200")

        // Both lengths are still known after the app is closed.
        app.terminate()
        open([])
        tap("Cover of Pride")
        tap("Same place in another copy")
        see("of 400 pages")
        see("10h long")
    }

    func testANoteIsKeptAndCanBeTakenAway() {
        openFresh()
        typeInFirstBook("Emma")
        tap("Reading it now")
        tap("Cover of Emma")
        tap("Book details")
        tap("My note")
        let page = app.textViews["My note"]
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        page.typeText("Lent by Ana")
        // Closing keeps it, the same as Save.
        tap("Close")
        see("Lent by Ana")
        picture("a note on a book")
        app.terminate()
        open([])
        tap("Cover of Emma")
        tap("Book details")
        see("Lent by Ana")
        tap("My note")
        XCTAssertTrue(page.waitForExistence(timeout: 10))
        page.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 11))
        tap("Save")
        XCTAssertTrue(app.staticTexts["Lent by Ana"].waitForNonExistence(timeout: 10))
    }

    /// Everything on the Edit page except a cover photo, and the date a book was started.
    func testEveryDetailOfABookIsKeptAfterTheAppCloses() {
        openFresh()
        typeInFirstBook("Emma", pages: "474")
        tap("Finished it")
        tap("2 stars")
        tap("Add to my stack")
        tap("Emma, ")
        tap("Add a date")
        XCTAssertTrue(button("Add a date").waitForNonExistence(timeout: 10))
        tap("Cover, stars and details")
        let cover = app.buttons["Cover 2"].isSelected ? "Cover 3" : "Cover 2"
        let colors = app.buttons[cover]
        // The row starts in the middle, at the color the book has.
        for _ in 0..<6 where colors.frame.minX < 0 {
            let any = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Cover ' AND NOT label CONTAINS ','")).allElementsBoundByIndex.first { $0.frame.minX > 0 && $0.frame.maxX < 200 }
            any?.swipeRight()
        }
        colors.tap()
        settle(colors, "selected == true", "The chosen color isn't marked")
        app.buttons["5 stars"].tap()
        for (field, text) in [("Title", " Woodhouse"), ("Author (optional)", "Jane Austen"), ("Pages (optional)", "9")] {
            let box = app.textFields[field]
            box.tap()
            box.typeText(text)
        }
        tap("Save")
        tap("Close")
        app.terminate()

        open()
        tap("Emma Woodhouse, ")
        see("Jane Austen")
        see("4,749")
        see("5 stars")
        dontSee("Add a date")
        tap("Cover, stars and details")
        XCTAssertTrue(app.textFields["Title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.textFields["Title"].value as? String, "Emma Woodhouse")
        XCTAssertEqual(app.textFields["Author (optional)"].value as? String, "Jane Austen")
        XCTAssertEqual(app.textFields["Pages (optional)"].value as? String, "4749")
        XCTAssertTrue(app.buttons[cover].isSelected, "The cover went back")
        XCTAssertTrue(app.buttons["5 stars"].isSelected, "The stars went back")
    }

    func testDeletingAllMyBooksEmptiesTheApp() {
        openFresh()
        typeInFirstBook("Emma")
        tap("Reading it now")
        see("1 of 10 free books used")
        tap("Year")
        tap("Settings")
        let row = button("Delete all my books")
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        see("Copies you saved stay where you put them.")
        app.buttons["Cancel"].firstMatch.tap()
        row.tap()
        see("Copies you saved stay where you put them.")
        app.buttons["Delete"].firstMatch.tap()
        see("0 of 10 free books used")
        // Gone for real: nothing comes back after the app is closed.
        app.terminate()
        open()
        see("Your stack starts with one book")
        dontSee("Emma")
    }

    func testAFullPhoneSaysSoAndKeepsTheBookOnScreen() {
        openFresh(["-noSpace", "YES"])
        typeInFirstBook("Emma")
        tap("Reading it now")
        see("That didn’t save. Your iPhone may be out of space.")
        app.alerts.buttons["OK"].tap()
        see("Emma")
        see("0 of 10 free books used")
    }
}
