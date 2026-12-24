import XCTest

/// Five minutes of random tapping, three times. It must never crash or get stuck.
final class RandomTapTests: ReaderTest {
    private func tapAround(seed: UInt64, step: Int?) {
        var random = Dice(state: seed)
        open(step: step)
        let end = Date().addingTimeInterval(300)
        while Date() < end {
            let place = CGVector(dx: Double.random(in: 0.03...0.97, using: &random), dy: Double.random(in: 0.06...0.96, using: &random))
            let spot = app.coordinate(withNormalizedOffset: place)
            switch Int.random(in: 0..<10, using: &random) {
            case 0: spot.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)))
            case 1: spot.doubleTap()
            default: spot.tap()
            }
            XCTAssertNotEqual(app.state, .notRunning, "The app closed itself")
            // A tap can lead to iPhone Settings or Safari, which is fine. Come back.
            if app.state != .runningForeground { app.activate() }
        }
        app.terminate()
        open(step: 11)
        see("My stack")
    }

    func testFromAFullStack() { tapAround(seed: 11, step: 11) }
    func testFromTheYear() { tapAround(seed: 7, step: 13) }
    func testFromTheVeryStart() { tapAround(seed: 3, step: nil) }

    private struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state ^ (state >> 29)
        }
    }
}
