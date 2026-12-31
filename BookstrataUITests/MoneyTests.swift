import StoreKitTest
import XCTest

/// Everything about the monthly plan, against Apple's pretend App Store.
final class MoneyTests: ReaderTest {
    private var store: SKTestSession!
    private static let plan = "app.bookstrata.books.unlimited.monthly"

    /// Apple's test App Store often needs longer to answer on the iOS 18 simulator. What it answers must still be right.
    override var patience: TimeInterval { ProcessInfo.processInfo.operatingSystemVersion.majorVersion < 26 ? 90 : 30 }

    /// Every test starts with nothing bought.
    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try SKTestSession(configurationFileNamed: "Bookstrata")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
    }

    override func tearDown() {
        app.terminate()
        store.clearTransactions()
        store.resetToDefaultState()
    }

    /// Ten books are used, and book 11 is asked for.
    private func reachThePaidScreen() {
        open(step: 11)
        see("10 of 10 free books used")
        tap("Want to read")
        // On iOS 26 the three tests after a failed payment lost this tap. The picture tells what lay over the app.
        for number in 1...4 where !button("Start The Odyssey").waitForExistence(timeout: 5) {
            wholeScreen("tap lost \(number)")
            app.terminate()
            open(step: 11)
            see("10 of 10 free books used")
            tap("Want to read")
        }
        tap("Start The Odyssey")
        see("Keep stacking")
    }

    func testBookElevenAsksOnceThenGoesIn() {
        reachThePaidScreen()
        see("$4.99")
        for words in ["a month", "Unlimited. Renews every month until you cancel.", "No limit on books", "A new stack style every month", "Your month in books", "Restore purchase", "Terms", "Privacy", "Not now"] { see(words) }
        picture("paid screen")
        tap("Not now")
        see("3 waiting")
        tap("Start The Odyssey")
        tap("Subscribe for $4.99 a month")
        see("The Odyssey is in.")
        picture("bought")
        tap("Start reading")
        see("2 waiting")
        dontSee("free books used")
        // No more selling: the next one just starts.
        tap("Start Walden")
        see("1 waiting")
        tap("My stack")
        see("Cover of The Odyssey")
        XCTAssertEqual(store.allTransactions().count, 1)
    }

    /// Every other way to start or add a book, with all 10 free places taken. Each has to stop at the price page.
    func testEveryWayToAddBookElevenAsksFirst() {
        let ways: [(name: String, steps: () -> Void)] = [
            ("Start on the list", { self.tap("Want to read"); self.tap("Start Walden") }),
            ("Start reading on the book's own page", { self.tap("Want to read"); self.tap("Cover of The Odyssey"); self.tap("Start reading") }),
            ("Start reading after searching my books", {
                self.tap("Search my books"); self.type("Odyssey", in: "Title or author"); self.tap("Cover of The Odyssey"); self.tap("Start reading")
            }),
            ("A found book, reading it now", { self.findABook(); self.tap("Reading it now") }),
            ("A found book, finished", { self.findABook(); self.tap("Finished it"); self.tap("Add to my stack") }),
            ("A typed book, reading it now", { self.typeABook(); self.tap("Reading it now") }),
            ("A typed book, finished", { self.typeABook(); self.tap("Finished it"); self.tap("Add to my stack") }),
        ]
        for way in ways {
            open(step: 11)
            see("10 of 10 free books used")
            way.steps()
            XCTAssertTrue(words("Keep stacking").waitForExistence(timeout: patience), "Book 11 went in for free: \(way.name)")
            app.terminate()
        }
    }

    private func findABook() {
        tap("Add a book")
        type("wuthering", in: "Title or author")
        tap("Cover of Wuthering Heights")
    }

    private func typeABook() {
        tap("Add a book")
        tap("Type it in instead")
        type("A Room of Ones Own", in: "Title")
        tap("Next")
    }

    /// The book that was waiting goes in just as it was filled in.
    func testAFinishedBookThatWasWaitingGoesInWithItsStars() {
        open(step: 11)
        see("10 of 10 free books used")
        typeABook()
        tap("Finished it")
        tap("3 stars")
        tap("Add to my stack")
        see("Keep stacking")
        tap("Subscribe for $4.99 a month")
        see("A Room of Ones Own is in.")
        tap("See my stack")
        see("10 finished")
        tap("A Room of Ones Own, ")
        see("3 stars")
    }

    /// The words on the way out are true before and after the 10 free books.
    func testNotNowNeverPromisesTooMuch() {
        reachThePaidScreen()
        see("Not now, keep my 10 free")
        tap("Privacy")
        see("Your books stay on your iPhone")
        app.terminate()
        open(step: 25)
        see("Your 10 free books are used.")
        tap("Want to read")
        dontSee("waiting")
        tap("Start Walden")
        see("Keep stacking")
        see("Not now")
        dontSee("keep my 10 free")
    }

    @MainActor func testCancellingChangesNothingAndSaysNothing() async throws {
        reachThePaidScreen()
        try await store.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        tap("Subscribe for $4.99 a month")
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 3))
        see("Keep stacking")
        tap("Not now")
        see("3 waiting, 10 of 10 free books used")
    }

    @MainActor func testAFailedPaymentSaysNothingWasCharged() async throws {
        reachThePaidScreen()
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        tap("Subscribe for $4.99 a month")
        see("Nothing was charged")
        app.alerts.buttons["OK"].tap()
        tap("Not now")
        see("3 waiting, 10 of 10 free books used")
    }

    func testAParentCanApprove() throws {
        store.askToBuyEnabled = true
        reachThePaidScreen()
        tap("Subscribe for $4.99 a month")
        see("Waiting for approval")
        app.alerts.buttons["OK"].tap()
        see("Keep stacking")
        let asked = try XCTUnwrap(store.allTransactions().first)
        try store.approveAskToBuyTransaction(identifier: asked.identifier)
        see("The Odyssey is in.")
        tap("Start reading")
        see("2 waiting")
    }

    func testAParentCanSayNo() throws {
        store.askToBuyEnabled = true
        reachThePaidScreen()
        tap("Subscribe for $4.99 a month")
        see("Waiting for approval")
        app.alerts.buttons["OK"].tap()
        let asked = try XCTUnwrap(store.allTransactions().first)
        writeDownWhatTheStoreSays("asking")
        try store.declineAskToBuyTransaction(identifier: asked.identifier)
        writeDownWhatTheStoreSays("a parent said no")
        see("Keep stacking")
        tap("Not now")
        see("3 waiting, 10 of 10 free books used")
    }

    func testAnInterruptedPurchaseFinishesLaterWithoutPayingTwice() throws {
        store.interruptedPurchasesEnabled = true
        reachThePaidScreen()
        tap("Subscribe for $4.99 a month")
        if app.alerts.buttons["OK"].waitForExistence(timeout: 5) { app.alerts.buttons["OK"].tap() }
        dontSee("The Odyssey is in.")
        // The purchase reaches the test App Store of iOS 18 late.
        let until = Date().addingTimeInterval(patience)
        while store.allTransactions().isEmpty, Date() < until { sleep(1) }
        store.interruptedPurchasesEnabled = false
        let held = try XCTUnwrap(store.allTransactions().first)
        try store.resolveIssueForTransaction(identifier: held.identifier)
        see("The Odyssey is in.")
        XCTAssertEqual(store.allTransactions().filter { $0.state == .purchased }.count, 1)
    }

    func testRestoring() throws {
        reachThePaidScreen()
        tap("Restore purchase")
        see("No active plan was found")
        app.alerts.buttons["OK"].tap()
        tap("Not now")
        app.terminate()

        // Bought on another iPhone.
        try store.buyProduct(productIdentifier: Self.plan)
        open(step: 11)
        see("9 finished")
        let count = words("free books used")
        XCTAssertTrue(count.waitForNonExistence(timeout: 10))
    }

    func testARefundLocksAgainAndKeepsEveryBook() throws {
        reachThePaidScreen()
        tap("Subscribe for $4.99 a month")
        see("The Odyssey is in.")
        tap("Start reading")
        let paid = try XCTUnwrap(store.allTransactions().first)
        try store.refundTransaction(identifier: paid.identifier)
        see("Your 10 free books are used.")
        tap("My stack")
        see("Cover of The Odyssey")
        see("Cover of Moby Dick")
    }

    @MainActor func testNoAppStoreMeansTryAgainAndNeverABlankPrice() async throws {
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        reachThePaidScreen()
        tap("Try again")
        see("can’t be reached")
        dontSee("$")
        try await store.setSimulatedError(nil, forAPI: .loadProducts)
        tap("Try again")
        see("$4.99")
        tap("Subscribe for $4.99 a month")
        see("The Odyssey is in.")
    }

    func testAPaidReaderStaysUnlimitedAfterReopening() {
        openFresh()
        tap("I have a Goodreads list")
        tap("Back")
        app.terminate()
        reachThePaidScreen()
        tap("Subscribe for $4.99 a month")
        see("The Odyssey is in.")
        app.terminate()
        open(step: 11)
        see("9 finished")
        XCTAssertTrue(words("free books used").waitForNonExistence(timeout: 10))
    }

    func testImportOffersAllForThePriceOrTheNewestTenFree() {
        open(step: 19)
        see("Unlimited brings in all 143.")
        see("$4.99")
        see("Renews every month until you cancel.")
        see("Bring my newest 10 and want to read, free")
        tap("Subscribe for $4.99 a month")
        see("128 finished")
        XCTAssertTrue(words("We found 143").waitForNonExistence(timeout: 10))
    }

    // MARK: Renewing, ending and payment trouble

    private func subscribe() {
        reachThePaidScreen()
        tap("Subscribe for $4.99 a month")
        see("The Odyssey is in.")
        tap("Start reading")
        see("2 waiting")
        tap("My stack")
    }

    /// A month lasts 30 seconds from here on. Set before buying.
    private func makeMonthsShort() { store.timeRate = .oneRenewalEveryThirtySeconds }

    /// Cancels, then waits for the paid month to run out by itself while the app stays open.
    private func letThePlanRunOut() throws {
        let paid = try XCTUnwrap(store.allTransactions().max { ($0.expirationDate ?? .distantPast) < ($1.expirationDate ?? .distantPast) })
        try store.disableAutoRenewForTransaction(identifier: paid.identifier)
        XCTAssertTrue(words("free books").waitForExistence(timeout: 90), "The app still thinks the plan is on")
        writeDownWhatTheStoreSays("the plan ran out")
    }

    /// Shows in the log whether a wrong answer came from the app or from Apple's pretend App Store.
    private func writeDownWhatTheStoreSays(_ after: String) {
        for one in store.allTransactions() {
            print("STORE after \(after): state \(one.state.rawValue), waiting for a parent \(one.pendingAskToBuyConfirmation), ends \(one.expirationDate.map { "\($0)" } ?? "never")")
        }
    }

    private func openSettings() {
        tap("Year")
        tap("Settings")
    }

    /// Everything the reader made is still there and still works. Only adding stops.
    private func checkNothingIsLostAndOnlyAddingStops() {
        see("Your 10 free books are used.")
        // Two numbers that seem to disagree would look like a mistake.
        dontSee("10 of 10")
        tap("Cover of The Odyssey")
        tap("Forward 25 pages")
        tap("Save")
        see("Page 25 of 541")
        tap("Persuasion")
        see("Pages")
        tap("Close")
        tap("Want to read")
        tap("Start Walden")
        see("Keep stacking")
        tap("Not now")
        see("Start Walden")
    }

    func testARenewalKeepsThePlanOn() throws {
        subscribe()
        try store.forceRenewalOfSubscription(productIdentifier: Self.plan)
        openSettings()
        see("Unlimited is on")
        see("Renews")
        see("Manage subscription")
    }

    func testAPlanThatRanOutKeepsEveryBook() throws {
        makeMonthsShort()
        subscribe()
        try letThePlanRunOut()
        checkNothingIsLostAndOnlyAddingStops()
        tap("My stack")
        openSettings()
        see("Your plan has ended. Every book is still here.")
    }

    func testCancellingKeepsThePaidMonth() throws {
        subscribe()
        let paid = try XCTUnwrap(store.allTransactions().last)
        try store.disableAutoRenewForTransaction(identifier: paid.identifier)
        openSettings()
        see("Unlimited is on")
        see("Cancelled. Stays on until")
    }

    func testAPaymentThatFailsIsExplainedAndNothingIsLost() throws {
        store.shouldEnterBillingRetryOnRenewal = true
        subscribe()
        try store.forceRenewalOfSubscription(productIdentifier: Self.plan)
        checkNothingIsLostAndOnlyAddingStops()
        tap("Start Walden")
        see("Apple couldn’t take your last payment.")
        see("Update how I pay")
        tap("Not now")
        // Paid after all.
        let held = try XCTUnwrap(store.allTransactions().last)
        try store.resolveIssueForTransaction(identifier: held.identifier)
        // The news can take a while. At the latest it is there when the reader comes back from paying.
        if !words("free books are used").waitForNonExistence(timeout: 15) {
            XCUIDevice.shared.press(.home)
            sleep(2)
            app.activate()
        }
        XCTAssertTrue(words("free books are used").waitForNonExistence(timeout: 15), "The plan stays off after the payment went through")
    }

    func testTheGracePeriodKeepsThePlanOnWhileAppleTriesAgain() throws {
        store.billingGracePeriodIsEnabled = true
        store.shouldEnterBillingRetryOnRenewal = true
        subscribe()
        try store.forceRenewalOfSubscription(productIdentifier: Self.plan)
        openSettings()
        see("Unlimited is on")
        see("Apple couldn’t take your last payment.")
    }

    func testSubscribingAgainAfterItEnded() throws {
        makeMonthsShort()
        subscribe()
        try letThePlanRunOut()
        see("Your 10 free books are used.")
        let ended = try XCTUnwrap(store.allTransactions().compactMap(\.expirationDate).max())
        tap("Want to read")
        tap("Start Walden")
        tap("Subscribe for $4.99 a month")
        see("Walden is in.")
        // A new month was really sold, not the old one handed back.
        writeDownWhatTheStoreSays("subscribing again")
        let newest = try XCTUnwrap(store.allTransactions().compactMap(\.expirationDate).max())
        XCTAssertGreaterThan(newest, ended, "The plan came back without a payment")
    }

    // MARK: The price page that shows by itself once

    private func addFirstBook() {
        openFresh(priceIsNews: true)
        tap("Add your first book")
        tap("Type it in instead")
        type("Walden", in: "Title")
        tap("Next")
        tap("Reading it now")
        // Apple's pretend App Store can need a moment to forget the plan from the test before.
        if !words("1 of 10 free books used").waitForExistence(timeout: 10) {
            app.terminate()
            open(priceIsNews: true)
        }
        see("1 of 10 free books used")
    }

    private func readTenPages() {
        tap("Cover of Walden")
        tap("Forward 10 pages")
        tap("Save")
    }

    private func dontMeetThePrice(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(words("All your books, one stack").waitForExistence(timeout: 6), "The price page came by itself", file: file, line: line)
    }

    func testThePricePageComesOnceAfterTheFirstResult() {
        addFirstBook()
        dontMeetThePrice()
        readTenPages()
        see("All your books, one stack")
        see("$4.99")
        picture("price page once")
        tap("Close")
        see("Page 10")
        readTenPages()
        see("Page 20")
        dontMeetThePrice()
        app.terminate()
        open(priceIsNews: true)
        readTenPages()
        see("Page 30")
        dontMeetThePrice()
    }

    func testAddingAFinishedBookIsAResultAndABookForLaterIsNot() {
        openFresh(priceIsNews: true)
        for (title, place) in [("Emma", "Want to read"), ("Walden", "Finished it")] {
            tap(place == "Finished it" ? "Add a book" : "Add your first book")
            tap("Type it in instead")
            type(title, in: "Title")
            tap("Next")
            dontMeetThePrice()
            tap(place)
            if place == "Finished it" { tap("Add to my stack") } else { dontMeetThePrice() }
        }
        see("All your books, one stack")
    }

    func testSubscribingOnThePageThatComesByItself() {
        addFirstBook()
        readTenPages()
        see("All your books, one stack")
        tap("Subscribe for $4.99 a month")
        see("Every book fits now.")
        tap("See my stack")
        see("Page 10")
        XCTAssertTrue(words("free books used").waitForNonExistence(timeout: patience))
        tap("Year")
        tap("Settings")
        let row = button("Restore purchase")
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(app.alerts["Unlimited is on."].waitForExistence(timeout: patience), "Restore doesn't find the plan")
    }

    func testThePricePageStaysAwayOnceSeenAnotherWay() {
        addFirstBook()
        tap("Year")
        tap("Settings")
        tap("Stack styles")
        tap("Use Bookshelf")
        see("$4.99")
        tap("Close")
        XCTAssertTrue(words("$4.99").waitForNonExistence(timeout: 10), "One tap closes the price page")
        see("Always free")
        tap("Close")
        XCTAssertTrue(words("Always free").waitForNonExistence(timeout: 10), "One tap closes the styles")
        tap("Back")
        XCTAssertTrue(words("Back up my books").waitForNonExistence(timeout: 10), "Settings is closed")
        tap("Books")
        readTenPages()
        see("Page 10")
        dontMeetThePrice()
    }

    @MainActor func testWithNoPriceTheStackStaysOpen() async throws {
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        addFirstBook()
        readTenPages()
        see("Page 10")
        dontMeetThePrice()
    }

    // MARK: What the plan gives every month

    func testPickingALockedStyleAsksThenDrawsTheStack() {
        open(step: 11)
        tap("Style")
        see("Newest, with Unlimited")
        see("Always free")
        dontSee("Coming")
        tap("Use Bookshelf")
        see("Part of Bookstrata Unlimited.")
        see("$4.99")
        tap("Not now")
        tap("Use Bookshelf")
        tap("Subscribe for $4.99 a month")
        see("Bookshelf is yours.")
        tap("See my stack")
        picture("bookshelf")
        tap("Style")
        see("Bookshelf is in use")
        tap("Use Color bands")
        tap("Style")
        see("Color bands is in use")
    }

    func testTheChosenStyleIsKeptAfterTheAppCloses() {
        open(step: 11)
        tap("Style")
        tap("Use Bookshelf")
        tap("Subscribe for $4.99 a month")
        see("Bookshelf is yours.")
        tap("See my stack")
        let choices: [(kept: String, next: String?)] = [("Bookshelf", "Use Loose pile"), ("Loose pile", "Use Color bands"), ("Color bands", nil)]
        for (kept, next) in choices {
            app.terminate()
            open(step: 11)
            XCTAssertTrue(words("free books used").waitForNonExistence(timeout: 10))
            tap("Style")
            see("\(kept) is in use")
            if let next { tap(next) }
        }
    }

    func testTheStyleGoesWithThePlanAndComesBackWithIt() throws {
        makeMonthsShort()
        open(step: 11)
        tap("Style")
        tap("Use Loose pile")
        tap("Subscribe for $4.99 a month")
        tap("See my stack")
        try letThePlanRunOut()
        see("free books used")
        tap("Style")
        see("Color bands is in use")
        tap("Close")
        see("9 finished")
    }

    func testTheMonthPageAsksThenOpens() {
        open(step: 13)
        // The plan from the test before is remembered until Apple's pretend App Store has answered.
        see("November in books, Unlimited")
        tap("November in books")
        see("Part of Bookstrata Unlimited.")
        see("November 2026: 1 book, 249 pages")
        tap("Subscribe for $4.99 a month")
        see("Your months are ready.")
        tap("See November")
        see("Share picture")
        tap("Month")
        tap("July 2026")
        see("July 2026: 1 book, 474 pages. Loved most, Emma. Read in, 23 days")
        picture("month")
        // Paid for, so from now on it opens at once.
        tap("Close")
        dontSee("November in books, Unlimited")
        tap("November in books")
        see("Share picture")
        dontSee("$4.99")
    }
}
