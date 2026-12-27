import Testing
@testable import BookstrataCore

@Suite struct SamePlaceInAnotherCopy {
    @Test func findsThePagePercentAndMinute() throws {
        let place = try #require(Place(page: 120, pages: 432))
        #expect(place.page(inCopyOf: 232) == 64)
        #expect(place.percent == 28)
        #expect(place.minutes(inRecordingOf: 695) == 193)
        #expect(place.page(inCopyOf: 432) == 120)
    }

    @Test func comesBackToThePage() {
        #expect(Place.page(at: 50, of: 100, pages: 432) == 216)
        #expect(Place.page(at: 193, of: 695, pages: 432) == 120)
        #expect(Place.page(at: 100, of: 100, pages: 432) == 432)
        #expect(Place.page(at: 0, of: 100, pages: 432) == 0)
        #expect(Place.page(at: 5, of: 0, pages: 432) == nil)
    }

    @Test func onlyTheEndIsTheEnd() throws {
        #expect(try #require(Place(page: 431, pages: 432)).percent == 99)
        #expect(try #require(Place(page: 431, pages: 432)).page(inCopyOf: 100) == 99)
        #expect(try #require(Place(page: 432, pages: 432)).percent == 100)
        #expect(try #require(Place(page: 0, pages: 432)).percent == 0)
        #expect(try #require(Place(page: 1, pages: 900)).percent == 1)
        #expect(Place(page: 5, pages: nil) == nil)
        #expect(try #require(Place(page: 900, pages: 432)).page == 432)
    }

    /// A longer or equal copy and back again must land on the same page, or readers drift each time they switch.
    @Test func goingThereAndBackLosesNothing() throws {
        for pages in [40, 232, 432, 1200] {
            for other in [pages, pages + 1, pages * 2, 1500] {
                for page in 0...pages {
                    let there = try #require(Place(page: page, pages: pages)).page(inCopyOf: other)
                    #expect(Place.page(at: there, of: other, pages: pages) == page)
                }
            }
        }
    }

    @Test func theShortestCopies() throws {
        let one = try #require(Place(page: 1, pages: 1))
        #expect(one.percent == 100 && one.page(inCopyOf: 300) == 300)
        let half = try #require(Place(page: 5, pages: 10)), all = try #require(Place(page: 10, pages: 10))
        #expect([0, 1, 2, 3].map(half.page(inCopyOf:)) == [0, 0, 1, 2])
        #expect([-1, 0, 1, 2].map(all.page(inCopyOf:)) == [0, 0, 1, 2])
    }
}
