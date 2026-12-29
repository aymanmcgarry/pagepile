import Foundation
import BookstrataCore
import Testing

/// What subscribers get every month.
struct MonthlyTests {
    private func day(_ text: String) -> Day { Day(text)! }
    private func finished(_ title: String, _ on: String?, stars: Int? = nil, pages: Int? = 200, started: String? = nil) -> Book {
        Book(title: title, pages: pages, shelf: .finished, started: started.map(day), finishes: [Finish(day: on.map(day), stars: stars)])
    }

    @Test func onlyColorBandsAreFreeAndTheNewestStyleIsLast() {
        #expect(StackStyle.allCases.first == .bands && !StackStyle.monthly.contains(.bands))
        #expect(StackStyle.monthly.count == StackStyle.allCases.count - 1)
        #expect(StackStyle.newest == StackStyle.allCases.last)
    }

    @Test func thePlanEndingShowsColorBandsAndKeepsTheChoice() {
        for style in StackStyle.allCases {
            #expect(StackStyle.shown(chosen: style, unlimited: true) == style)
            #expect(StackStyle.shown(chosen: style, unlimited: false) == .bands)
        }
    }

    @Test func bigCoversFitOnTheMonthCard() {
        for (count, width) in [(1, 116.0), (2, 116), (3, 98), (4, nil)] as [(Int, Double?)] {
            let month = MonthInBooks(day("2026-05-01"), in: Library(books: (1...count).map { finished("Book \($0)", "2026-05-0\($0)") }))
            #expect(month.bigCoverWidth == width)
            #expect((width ?? 0) * Double(count) + 8 * Double(count - 1) <= 312)
        }
    }

    @Test func thePlanEndingLocksNoBook() throws {
        var library = Library()
        for number in 1...25 { try library.add(finished("Book \(number)", "2027-01-05"), unlimited: true) }
        let reading = Book(title: "Open", pages: 100, shelf: .reading)
        try library.add(reading, unlimited: true)
        // The plan has ended from here on.
        #expect(library.books.count == 26 && library.stack.count == 25)
        try library.setPage(40, for: reading.id)
        try library.finish(reading.id, on: day("2027-02-02"), stars: 5)
        try library.readAgain(library.books[0].id, on: day("2027-02-03"))
        var edited = library.books[1]
        edited.title = "Renamed"
        try library.update(edited)
        #expect(try LibraryFile.decode(LibraryFile.encode(library)).books.count == 26)
        #expect(throws: LibraryError.freeLimitReached) { try library.add(Book(title: "One more", shelf: .reading), unlimited: false) }
        #expect(library.books.count == 26)
    }

    @Test func aMonthIsMadeFromTheReadersOwnBooks() throws {
        let library = Library(books: [
            finished("June book", "2026-06-30"),
            finished("Emma", "2026-07-12", stars: 4, pages: 474, started: "2026-06-20"),
            finished("Treasure Island", "2026-07-31", stars: 5, pages: 240, started: "2026-07-26"),
            finished("No date", nil), finished("August book", "2026-08-01"),
        ])
        let july = MonthInBooks(day("2026-07-15"), in: library)
        #expect(july.bands.map(\.book.title) == ["Emma", "Treasure Island"])
        #expect(july.pages == 714 && july.averageStars == 4.5 && july.countBefore == 1)
        #expect(july.lovedMost?.title == "Treasure Island" && july.longest?.title == "Emma")
        #expect(july.fastest?.book.title == "Treasure Island" && july.fastest?.days == 6)
        #expect(MonthInBooks.months(in: library) == [day("2026-08-01"), day("2026-07-01"), day("2026-06-01")])
    }

    @Test func aMonthWithNothingKnownSaysNothing() {
        let month = MonthInBooks(day("2026-01-01"), in: Library(books: [finished("Plain", "2026-01-09", pages: nil)]))
        #expect(month.count == 1 && month.pages == 0)
        #expect(month.averageStars == nil && month.lovedMost == nil && month.longest == nil && month.fastest == nil)
    }

    @Test func aSecondReadingCountsInItsOwnMonth() {
        let twice = Book(title: "Twice", pages: 100, shelf: .finished, started: day("2026-05-01"), finishes: [Finish(day: day("2025-12-02")), Finish(day: day("2026-05-03"))])
        let library = Library(books: [twice])
        #expect(MonthInBooks(day("2025-12-01"), in: library).fastest == nil)
        #expect(MonthInBooks(day("2026-05-01"), in: library).fastest?.days == 3)
    }

    @Test func monthsAndDaysAddUpAcrossYears() {
        #expect(day("2026-12-31").addingMonths(1) == day("2027-01-01"))
        #expect(day("2026-01-31").addingMonths(-1) == day("2025-12-01"))
        #expect(day("2024-02-28").days(until: day("2024-03-01")) == 2)
        #expect(day("2025-12-31").days(until: day("2026-01-01")) == 1)
        #expect(day("2026-01-01").days(until: day("2027-01-01")) == 365)
    }

    @Test func shelvesHoldEveryBookInOrder() {
        #expect(shelves(widths: [], room: 100, gap: 2).isEmpty)
        #expect(shelves(widths: [40, 40, 40], room: 100, gap: 2) == [0..<2, 2..<3])
        #expect(shelves(widths: [300, 10], room: 100, gap: 2) == [0..<1, 1..<2])
        let many = shelves(widths: (0..<2000).map { 44 + Double($0 % 30) }, room: 353, gap: 2)
        #expect(many.flatMap { Array($0) } == Array(0..<2000))
    }
}
