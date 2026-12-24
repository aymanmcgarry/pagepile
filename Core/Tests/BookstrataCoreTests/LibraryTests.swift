import Foundation
import Testing
@testable import BookstrataCore

private func day(_ text: String) -> Day { Day(text)! }
private func finished(_ title: String, _ on: String?, pages: Int? = 100, added: Double = 0) -> Book {
    Book(title: title, author: "A", pages: pages, shelf: .finished, finishes: [Finish(day: on.map(day))], added: Date(timeIntervalSince1970: added))
}
private func full() -> Library { Library(books: (1...10).map { finished("Book \($0)", "2026-01-\($0 + 9)") }) }

@Suite struct FreeLimit {
    @Test func tenBooksAreFreeAndTheEleventhIsRefusedWithoutChangingAnything() throws {
        var library = Library()
        for number in 1...10 { try library.add(finished("Book \(number)", "2026-01-01"), unlimited: false) }
        #expect(library.freeBooksUsed == 10)
        let before = library
        #expect(throws: LibraryError.freeLimitReached) { try library.add(Book(title: "Eleven", shelf: .reading), unlimited: false) }
        #expect(library == before)
        try library.add(Book(title: "Eleven", shelf: .reading), unlimited: true)
        #expect(library.freeBooksUsed == 11)
    }

    @Test func addingTheSameBookTwiceByDoubleTapKeepsOne() throws {
        var library = Library()
        let book = Book(title: "Emma", shelf: .reading)
        try library.add(book, unlimited: false)
        try library.add(book, unlimited: false)
        #expect(library.books.count == 1)
    }

    @Test func twoThousandBooksStayQuick() throws {
        let books = (0..<2000).map { Book(title: "Book \($0)", author: "Writer", pages: 300, shelf: .finished, finishes: [Finish(day: Day(year: 2007 + $0 / 100, month: $0 % 12 + 1, day: 1))]) }
        let library = Library(books: books)
        let start = ContinuousClock.now
        #expect(library.stack.count == 2000)
        #expect(library.search("book 1999").count == 1)
        #expect(YearInBooks(2026, in: library).count == 100)
        #expect(try LibraryFile.decode(LibraryFile.encode(library)).books.count == 2000)
        #expect(ContinuousClock.now - start < .seconds(3))
    }

    @Test func wantToReadIsAlwaysFreeButStartingOneUsesAPlace() throws {
        var library = full()
        let book = Book(title: "The Odyssey", shelf: .wantToRead)
        try library.add(book, unlimited: false)
        #expect(library.freeBooksUsed == 10)
        #expect(throws: LibraryError.freeLimitReached) { try library.start(book.id, on: day("2026-11-28"), unlimited: false) }
        #expect(library.book(book.id)?.shelf == .wantToRead)
        try library.start(book.id, on: day("2026-11-28"), unlimited: true)
        #expect(library.book(book.id)?.shelf == .reading)
    }

    @Test func deletingFreesAPlace() throws {
        var library = full()
        try library.delete(library.books[0].id)
        #expect(library.hasRoom(unlimited: false))
    }

    @Test func finishingAndReadingAgainNeverNeedPayment() throws {
        var library = Library(books: full().books.dropLast() + [Book(title: "Moby Dick", pages: 635, shelf: .reading, page: 212)])
        let id = library.books[9].id
        try library.finish(id, on: day("2026-12-01"), stars: 5)
        try library.readAgain(id, on: day("2026-12-02"))
        #expect(library.freeBooksUsed == 10)
        #expect(library.book(id)?.page == 0)
        #expect(library.book(id)?.finishes == [Finish(day: day("2026-12-01"), stars: 5)])
    }

    @Test func booksPastTheLimitCanStillBeEditedAndFinished() throws {
        var library = full()
        let extra = Book(title: "Eleven", pages: 200, shelf: .reading)
        try library.add(extra, unlimited: true)
        try library.setPage(50, for: extra.id)
        try library.finish(extra.id, on: day("2026-12-01"), stars: nil)
        #expect(library.book(extra.id)?.shelf == .finished)
    }
}

@Suite struct Changes {
    @Test func pageStaysInsideTheBook() throws {
        let book = Book(title: "Emma", pages: 474, shelf: .reading)
        var library = Library(books: [book])
        try library.setPage(900, for: book.id)
        #expect(library.book(book.id)?.page == 474)
        try library.setPage(-5, for: book.id)
        #expect(library.book(book.id)?.page == 0)
    }

    @Test func progressIsUnknownWithoutAPageCount() {
        #expect(Book(title: "Emma", shelf: .reading, page: 40).progress == nil)
        #expect(Book(title: "Emma", pages: 80, shelf: .reading, page: 40).progress == 0.5)
    }

    @Test func editingCannotMoveABookPastTheLimit() throws {
        let book = Book(title: "Walden", shelf: .wantToRead)
        var library = Library(books: [book])
        var edited = book
        edited.title = "Walden, or Life in the Woods"
        edited.shelf = .finished
        try library.update(edited)
        #expect(library.book(book.id)?.shelf == .wantToRead)
        #expect(library.book(book.id)?.title == "Walden, or Life in the Woods")
        edited.title = "  "
        #expect(throws: LibraryError.titleMissing) { try library.update(edited) }
    }

    @Test func finishingTwiceByAccidentCountsOnce() throws {
        let book = Book(title: "Emma", shelf: .reading)
        var library = Library(books: [book])
        try library.finish(book.id, on: day("2026-07-12"), stars: 4)
        try library.finish(book.id, on: day("2026-07-12"), stars: 4)
        #expect(library.stack.count == 1)
    }

    @Test func stackIsNewestFirstWithUndatedAtTheBottom() {
        let library = Library(books: [finished("No date", nil, added: 99), finished("Old", "2026-01-18"), finished("New", "2026-11-16")])
        #expect(library.stack.map(\.book.title) == ["New", "Old", "No date"])
    }

    @Test func searchIgnoresCaseAndAccents() {
        let library = Library(books: [Book(title: "Jane Eyre", author: "Charlotte Brontë", shelf: .finished), Book(title: "Emma", author: "Jane Austen", shelf: .finished)])
        #expect(library.search("bronte").map(\.title) == ["Jane Eyre"])
        #expect(library.search("JANE").count == 2)
        #expect(library.search("  ").isEmpty)
    }
}

@Suite struct Years {
    @Test func countsEachFinishInItsOwnYear() {
        var again = finished("Emma", "2025-07-12", pages: 474)
        again.finishes.append(Finish(day: day("2026-02-01")))
        let library = Library(books: [again, finished("Dracula", "2026-04-21", pages: 418), finished("No pages", "2026-04-01", pages: nil), finished("Undated", nil)])
        let year = YearInBooks(2026, in: library)
        #expect(year.count == 3)
        #expect(year.pages == 892)
        #expect(year.pagesPerBook == 446)
        #expect(year.months[3].map(\.book.title) == ["No pages", "Dracula"])
        #expect(year.goalProgress == 0.25)
        #expect(YearInBooks.years(in: library, current: 2027) == [2027, 2026, 2025])
    }

    @Test func goalStaysSensible() {
        var library = Library()
        library.goal = 0
        #expect(library.goal == 1)
        library.goal = 5000
        #expect(library.goal == 999)
    }
}

@Suite struct Days {
    @Test func refusesDaysThatDoNotExist() {
        #expect(Day("2026-02-29") == nil)
        #expect(Day("2028-02-29") != nil)
        #expect(Day("2100-02-29") == nil)
        #expect(Day("2026/1/8")?.description == "2026-01-08")
        #expect(Day("") == nil)
    }

    @Test func survivesATripThroughEveryTimeZone() {
        for zone in ["Pacific/Kiritimati", "Pacific/Pago_Pago", "America/Chicago", "Asia/Kolkata"] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone)!
            #expect(Day(day("2026-03-08").date(calendar: calendar), calendar: calendar) == day("2026-03-08"))
        }
    }

    @Test func usesTheGregorianYearOnABuddhistCalendarPhone() {
        var calendar = Calendar(identifier: .buddhist)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        #expect(Day(Date(timeIntervalSince1970: 1_800_000_000), calendar: calendar).year == 2027)
    }
}

@Suite struct Isbns {
    @Test func acceptsBothLengthsAndRejectsTypos() {
        #expect(ISBN.normalize("0-306-40615-2") == "9780306406157")
        #expect(ISBN.normalize("978-0-306-40615-7") == "9780306406157")
        #expect(ISBN.normalize("080442957X") == "9780804429573")
        #expect(ISBN.normalize("9780306406158") == nil)
        #expect(ISBN.normalize("4006381333931") == nil)
        #expect(ISBN.normalize("") == nil)
    }
}
