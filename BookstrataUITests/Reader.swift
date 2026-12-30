import XCTest

/// A pretend reader: opens the app, taps by name and looks for words.
class ReaderTest: XCTestCase {
    let app = XCUIApplication()

    /// How many seconds an answer may take.
    var patience: TimeInterval { 10 }

    override func setUpWithError() throws { continueAfterFailure = false }

    /// The whole screen at the moment a test fails, also what Apple may have laid over the app.
    override func record(_ issue: XCTIssue) {
        wholeScreen("failed")
        super.record(issue)
    }

    func wholeScreen(_ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = name
        picture.lifetime = .keepAlways
        add(picture)
    }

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

    /// A tap on a page that is still sliding in can get lost. A person would tap again, once.
    func tap(_ start: String, opening next: String, file: StaticString = #filePath, line: UInt = #line) {
        tap(start, file: file, line: line)
        if !button(next).waitForExistence(timeout: 5) { tap(start, file: file, line: line) }
        XCTAssertTrue(button(next).waitForExistence(timeout: patience), "\(start) doesn't open \(next)", file: file, line: line)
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
        // A tap can come too early on a page that is still sliding in.
        if !app.keyboards.firstMatch.waitForExistence(timeout: 5) { box.tap() }
        box.typeText(text)
    }

    /// The covers in a list of books must not lie over each other. They are 46 wide there, and larger on the page underneath.
    func rowsStandApart(file: StaticString = #filePath, line: UInt = #line) {
        let covers = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Cover of ")).allElementsBoundByIndex
            .map(\.frame).filter { $0.width > 40 && $0.width < 52 }.sorted { $0.minY < $1.minY }
        XCTAssertGreaterThan(covers.count, 1, "No two rows to compare", file: file, line: line)
        for (upper, lower) in zip(covers, covers.dropFirst()) {
            XCTAssertGreaterThanOrEqual(lower.minY, upper.maxY, "Two rows lie over each other", file: file, line: line)
        }
    }

    /// What is typed in a question must stand out from the box around it. The value alone doesn't tell: white on pink has the right value too.
    func seeWhatIsTyped(file: StaticString = #filePath, line: UInt = #line) {
        // An empty box shows a pale hint, which is not what anyone typed.
        let boxes = app.alerts.textFields.allElementsBoundByIndex.filter {
            let value = $0.value as? String ?? ""
            return !value.isEmpty && value != $0.placeholderValue
        }
        XCTAssertFalse(boxes.isEmpty, "Nothing is typed in a question", file: file, line: line)
        picture("question \(boxes.compactMap { $0.value as? String }.joined(separator: " "))")
        for name in ["Cancel", "Set"] {
            let button = app.alerts.buttons[name].firstMatch
            guard button.exists, let shot = button.screenshot().image.cgImage else { continue }
            // Apple's own glass over whatever is underneath. Blue on dark glass gave 1.6 to 2.2.
            XCTAssertGreaterThan(Self.contrast(in: shot, graysOnly: false), 2.5, "\(name) is hard to read", file: file, line: line)
        }
        for box in boxes {
            guard let shot = box.screenshot().image.cgImage else { return XCTFail("No picture of the box", file: file, line: line) }
            let contrast = Self.contrast(in: shot, graysOnly: true)
            XCTAssertGreaterThan(contrast, 4.5, "Typed text is hard to read: \(box.label) \(box.value ?? "")", file: file, line: line)
        }
    }

    /// The contrast between the box and what stands out most on it. In a text box colors are left out, because the blinking line is blue.
    static func contrast(in shot: CGImage, graysOnly: Bool) -> Double {
        let (width, height) = (shot.width, shot.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let page = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                   bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        page.draw(shot, in: CGRect(x: 0, y: 0, width: width, height: height))
        func light(_ value: UInt8) -> Double {
            let part = Double(value) / 255
            return part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
        }
        let table = (0...255).map { light(UInt8($0)) }
        var all: [Double] = [], grays: [Double] = []
        // The rim of the box has shine and corners, so only its middle counts.
        for y in height / 5 ..< height * 4 / 5 {
            for x in width / 30 ..< width * 29 / 30 {
                let at = (y * width + x) * 4
                let (red, green, blue) = (bytes[at], bytes[at + 1], bytes[at + 2])
                let bright = 0.2126 * table[Int(red)] + 0.7152 * table[Int(green)] + 0.0722 * table[Int(blue)]
                all.append(bright)
                if !graysOnly || max(red, green, blue) - min(red, green, blue) < 30 { grays.append(bright) }
            }
        }
        guard !all.isEmpty else { return 0 }
        let box = all.sorted()[all.count / 2]
        let contrasts = grays.map { (max($0, box) + 0.05) / (min($0, box) + 0.05) }.sorted(by: >)
        // One odd point is not a digit.
        return contrasts.count > 20 ? contrasts[20] : 1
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

    /// iOS 18 calls the button Move. Sometimes the page opens on the list of all places, which has no such button yet.
    func saveTheFile() {
        XCTAssertTrue(fileSheet.waitForExistence(timeout: 20))
        let save = fileSheet.buttons.matching(NSPredicate(format: "label IN {'Save', 'Move'}")).firstMatch
        if !save.waitForExistence(timeout: 5) { cells["DOC.sidebar.item.On My iPhone"].firstMatch.tap() }
        XCTAssertTrue(save.waitForExistence(timeout: 20), "Nothing to save with")
        save.tap()
        // The same name from an earlier try.
        if buttons["Replace"].waitForExistence(timeout: 3) { buttons["Replace"].tap() }
        XCTAssertTrue(fileSheet.waitForNonExistence(timeout: 20))
    }

    /// Inside a folder, the page has no Cancel, only a way back to all places. Pulling it down closes it from everywhere.
    func leaveFileSheet() {
        let cancel = fileSheet.buttons["Cancel"].firstMatch
        if cancel.exists { return cancel.tap() }
        let top = fileSheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        top.press(forDuration: 0.1, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 600)))
    }
}
