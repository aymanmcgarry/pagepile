import StoreKitTest
import XCTest

/// Uses the app the way a reader does, on the simulator.
final class WalkthroughTests: XCTestCase {
    private let app = XCUIApplication()

    private var store: SKTestSession!

    /// Every test starts with nothing bought.
    override func setUpWithError() throws {
        continueAfterFailure = false
        store = try SKTestSession(configurationFileNamed: "Pagepile")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
    }

    override func tearDown() { store.clearTransactions() }

    private func tap(_ start: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 6), "No button \(start)", file: file, line: line)
        button.tap()
    }

    private func see(_ words: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 6), "Can't see \(words)", file: file, line: line)
    }

    private func picture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testFirstBookFromTypingToTheStack() {
        app.launch()
        tap("Add your first book")
        tap("Type it in instead")
        let title = app.textFields["Title"]
        XCTAssertTrue(title.waitForExistence(timeout: 6))
        title.tap()
        title.typeText("A Room of Ones Own")
        app.textFields["Pages (optional)"].tap()
        app.textFields["Pages (optional)"].typeText("40")
        picture("typing")
        tap("Next")
        tap("Reading it now")
        see("1 of 10 free books used")
        see("Page 0 of 40")

        tap("Cover of A Room")
        tap("Forward 25 pages")
        tap("Save")
        see("Page 25 of 40")

        // Saved for real: it is still there after the app is closed.
        app.terminate()
        app.launch()
        see("Page 25 of 40")

        tap("Cover of A Room")
        tap("Forward 25 pages")
        tap("Save")
        see("Finished.")
        tap("4 stars")
        picture("finish")
        tap("Add to my stack")
        see("1 finished, 1 of 10 free books used")
        tap("A Room of Ones Own")
        see("Read it again")
        see("4 stars")
        tap("Delete this book")
        XCTAssertTrue(app.buttons["Delete"].waitForExistence(timeout: 6))
        app.buttons["Delete"].firstMatch.tap()
        see("Your stack starts with one book")
    }

    func testBookElevenAsksOnceThenGoesIn() {
        app.launchArguments = ["-demo", "11"]
        app.launch()
        tap("Want to read")
        tap("Start The Odyssey")
        see("Keep stacking.")
        tap("Not now")
        see("Want to read")
        tap("Start The Odyssey")
        tap("Go unlimited")
        see("The Odyssey is in.")
        tap("Start reading")
        see("2 waiting")
        tap("My stack")
        see("9 finished")
        see("Cover of The Odyssey")
    }

    func testSearchFindsAWellKnownBook() {
        app.launchArguments = ["-demo", "2"]
        app.launch()
        app.textFields["Title or author"].tap()
        app.textFields["Title or author"].typeText("de and prej")
        tap("Cover of Pride and Prejudice")
        see("Want to read")
        picture("found")
    }
}
