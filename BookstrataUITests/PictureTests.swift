import XCTest

/// Pictures to look at by hand, for a phone that can't be photographed from outside.
final class PictureTests: ReaderTest {
    func testEveryScreen() {
        for step in [1, 2, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 22, 23, 26] {
            open(step: step, ["-picturePrice", "YES"])
            XCTAssertTrue(app.staticTexts.firstMatch.waitForExistence(timeout: 10), "Step \(step) is empty")
            // Let the page finish sliding in.
            sleep(2)
            picture("step-\(step)")
            app.terminate()
        }
    }
}
