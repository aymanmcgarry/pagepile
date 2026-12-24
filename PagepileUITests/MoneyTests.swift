import StoreKitTest
import XCTest

/// Everything about the one purchase, against Apple's pretend App Store.
final class MoneyTests: ReaderTest {
    private var store: SKTestSession!

    /// Every test starts with nothing bought.
    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try SKTestSession(configurationFileNamed: "Pagepile")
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
        tap("Start The Odyssey")
        see("Keep stacking.")
    }

    func testBookElevenAsksOnceThenGoesIn() {
        reachThePaidScreen()
        see("$9.99 once")
        for words in ["Pay once. No subscription", "Restore purchase", "Terms", "Privacy", "Not now"] { see(words) }
        picture("paid screen")
        tap("Not now")
        see("3 waiting")
        tap("Start The Odyssey")
        tap("Go unlimited")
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

    func testCancellingChangesNothingAndSaysNothing() async throws {
        reachThePaidScreen()
        try await store.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        tap("Go unlimited")
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 3))
        see("Keep stacking.")
        tap("Not now")
        see("3 waiting, 10 of 10 free books used")
    }

    func testAFailedPaymentSaysNothingWasCharged() async throws {
        reachThePaidScreen()
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        tap("Go unlimited")
        see("Nothing was charged")
        app.alerts.buttons["OK"].tap()
        tap("Not now")
        see("3 waiting, 10 of 10 free books used")
    }

    func testAParentCanApprove() throws {
        store.askToBuyEnabled = true
        reachThePaidScreen()
        tap("Go unlimited")
        see("Waiting for approval")
        app.alerts.buttons["OK"].tap()
        see("Keep stacking.")
        let asked = try XCTUnwrap(store.allTransactions().first)
        try store.approveAskToBuyTransaction(identifier: asked.identifier)
        see("The Odyssey is in.")
        tap("Start reading")
        see("2 waiting")
    }

    func testAParentCanSayNo() throws {
        store.askToBuyEnabled = true
        reachThePaidScreen()
        tap("Go unlimited")
        see("Waiting for approval")
        app.alerts.buttons["OK"].tap()
        let asked = try XCTUnwrap(store.allTransactions().first)
        try store.declineAskToBuyTransaction(identifier: asked.identifier)
        see("Keep stacking.")
        tap("Not now")
        see("3 waiting, 10 of 10 free books used")
    }

    func testAnInterruptedPurchaseFinishesLaterWithoutPayingTwice() throws {
        store.interruptedPurchasesEnabled = true
        reachThePaidScreen()
        tap("Go unlimited")
        if app.alerts.buttons["OK"].waitForExistence(timeout: 5) { app.alerts.buttons["OK"].tap() }
        dontSee("The Odyssey is in.")
        store.interruptedPurchasesEnabled = false
        let held = try XCTUnwrap(store.allTransactions().first)
        try store.resolveIssueForInterruptedTransaction(identifier: held.identifier)
        see("The Odyssey is in.")
        XCTAssertEqual(store.allTransactions().filter { $0.state == .purchased }.count, 1)
    }

    func testRestoring() throws {
        reachThePaidScreen()
        tap("Restore purchase")
        see("No earlier purchase was found")
        app.alerts.buttons["OK"].tap()
        tap("Not now")
        app.terminate()

        // Bought on another iPhone.
        try store.buyProduct(productIdentifier: "app.pagepile.books.unlimited")
        open(step: 11)
        see("9 finished")
        let count = words("free books used")
        XCTAssertTrue(count.waitForNonExistence(timeout: 10))
    }

    func testARefundLocksAgainAndKeepsEveryBook() throws {
        reachThePaidScreen()
        tap("Go unlimited")
        see("The Odyssey is in.")
        tap("Start reading")
        let paid = try XCTUnwrap(store.allTransactions().first)
        try store.refundTransaction(identifier: paid.identifier)
        see("10 of 10 free books used")
        tap("My stack")
        see("9 finished")
        see("Cover of The Odyssey")
        see("Cover of Moby Dick")
    }

    func testNoAppStoreMeansTryAgainAndNeverABlankPrice() async throws {
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        reachThePaidScreen()
        tap("Try again")
        see("can’t be reached")
        dontSee("$")
        try await store.setSimulatedError(nil, forAPI: .loadProducts)
        tap("Try again")
        see("$9.99 once")
        tap("Go unlimited")
        see("The Odyssey is in.")
    }

    func testAPaidReaderStaysUnlimitedAfterReopening() {
        openFresh()
        tap("I have a Goodreads list")
        tap("Back")
        app.terminate()
        reachThePaidScreen()
        tap("Go unlimited")
        see("The Odyssey is in.")
        app.terminate()
        open(step: 11)
        see("9 finished")
        XCTAssertTrue(words("free books used").waitForNonExistence(timeout: 10))
    }

    func testImportOffersAllForThePriceOrTheNewestTenFree() {
        open(step: 19)
        see("Bring all 143, $9.99 once")
        see("Bring my newest 10 and want to read, free")
        tap("Bring all 143")
        XCTAssertTrue(words("We found 143").waitForNonExistence(timeout: 10))
    }
}
