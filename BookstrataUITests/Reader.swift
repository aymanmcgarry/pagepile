import XCTest

/// A pretend reader: opens the app, taps by name and looks for words.
class ReaderTest: XCTestCase {
    let app = XCUIApplication()

    /// How many seconds an answer may take.
    var patience: TimeInterval { 10 }

    override func setUpWithError() throws { continueAfterFailure = false }

    /// Which break from Tools/break_screens.py or Tools/every_if.py is on. None, except when the tests themselves are being tested.
    private let broken = ProcessInfo.processInfo.environment["BREAK"].map { ["-break", $0] } ?? []

    /// The price page that shows by itself once stays away, except in the tests about it.
    func open(step: Int? = nil, _ more: [String] = [], priceIsNews: Bool = false) {
        let test = name.split(whereSeparator: { "[] -".contains($0) }).last.map(String.init) ?? ""
        app.launchArguments = (step.map { ["-demo", "\($0)"] } ?? []) + (priceIsNews ? [] : ["-pricePageSeen", "YES"]) + broken + ["-test", test] + more
        app.launch()
    }

    /// Removes everything saved by an earlier test.
    func openFresh(_ more: [String] = [], priceIsNews: Bool = false) { open(["-startOver", "YES"] + more, priceIsNews: priceIsNews) }

    func button(_ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
    }

    func tap(_ start: String, file: StaticString = #filePath, line: UInt = #line) {
        let found = button(start)
        XCTAssertTrue(found.waitForExistence(timeout: patience), "No button \(start)", file: file, line: line)
        if found.isHittable { return found.tap() }
        // A screen underneath can have a button with the same name. A person can only tap the one on top.
        let all = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).allElementsBoundByIndex
        (all.first { $0.isHittable } ?? found).tap()
    }

    func see(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(words(text).waitForExistence(timeout: patience), "Can't see \(text)", file: file, line: line)
    }

    func dontSee(_ text: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(words(text).exists, "Should not see \(text)", file: file, line: line)
    }

    func words(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    /// Waits until something is so, because a screen needs a moment to follow a finger.
    func settle(_ element: XCUIElement, _ rule: String, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        let done = XCTNSPredicateExpectation(predicate: NSPredicate(format: rule), object: element)
        XCTAssertEqual(XCTWaiter().wait(for: [done], timeout: patience), .completed, message, file: file, line: line)
    }

    func type(_ text: String, in field: String, file: StaticString = #filePath, line: UInt = #line) {
        let box = app.textFields[field]
        XCTAssertTrue(box.waitForExistence(timeout: patience), "No box \(field)", file: file, line: line)
        box.tap()
        box.typeText(text)
    }

    func picture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

extension XCUIApplication {
    /// Apple's page for choosing where a file goes. It has a button to leave it.
    var fileSheet: XCUIElement { navigationBars["FullDocumentManagerViewControllerNavigationBar"].firstMatch }
}
