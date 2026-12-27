import Foundation
import Testing
@testable import BookstrataCore

/// The edges of each rule. Tools/break_lines.py found that nothing looked at these.
private func day(_ text: String) -> Day { Day(text)! }
private func at(_ seconds: Double) -> Date { Date(timeIntervalSince1970: 1_790_000_000 + seconds) }

@Suite struct OneBook {
    @Test func pagesAndProgress() {
        #expect(Book(title: "A", pages: 1, shelf: .reading).pages == 1)
        #expect(Book(title: "A", pages: 0, shelf: .reading).pages == nil)
        #expect(Book(title: "A", pages: -3, shelf: .reading).pages == nil)
        #expect(Book(title: "A", shelf: .reading).page == 0)
        #expect(Book(title: "A", pages: 1, shelf: .reading, page: 1).progress == 1)
        #expect(Book(title: "A", pages: 10, shelf: .reading, page: 25).progress == 1)
        #expect(Book(title: "A", pages: 10, shelf: .reading, page: -1).progress == 0)
        var none = Book(title: "A", shelf: .reading)
        none.pages = 0
        #expect(none.progress == nil)
    }

    @Test func aStarRatingIsOneToFive() { #expect((0...6).map { Finish(day: nil, stars: $0).stars } == [nil, 1, 2, 3, 4, 5, nil]) }

    @Test func theSameBookIsNoticedByNumberOrByTitleAndAuthor() {
        let saved = Book(title: "Emma", author: "Jane Austen", isbn: "9780306406157", shelf: .finished)
        let library = Library(books: [saved])
        #expect(library.existing(like: Book(title: "Another title", author: "X", isbn: "9780306406157", shelf: .wantToRead)) == saved)
        #expect(library.existing(like: Book(title: "ÉMMA!", author: "jane austen", shelf: .wantToRead)) == saved)
        #expect(library.existing(like: Book(title: "Emma", author: "Someone Else", shelf: .wantToRead)) == nil)
        #expect(library.existing(like: Book(title: "Persuasion", author: "Jane Austen", isbn: "9780804429573", shelf: .wantToRead)) == nil)
        #expect(Library(books: [Book(title: "A", shelf: .reading)]).existing(like: Book(title: "B", shelf: .reading)) == nil)
    }

    @Test func shortIsbnsNeedTheirCheckDigit() {
        for (short, long) in [("0141439513", "9780141439518"), ("0306406152", "9780306406157"), ("0451524934", "9780451524935"), ("0061120081", "9780061120084")] { #expect(ISBN.normalize(short) == long) }
        #expect(ISBN.normalize("0141439514") == nil)
        #expect(ISBN.normalize("X141439513") == nil)
        #expect(ISBN.normalize("978030640615X") == nil)
        #expect(ISBN.normalize("9791032305690") == "9791032305690")
        // The last digit is 0 here, which is where the sum wraps around.
        #expect(ISBN.normalize("9780000000200") == "9780000000200")
    }

    /// The same book keeps its cover on every phone and after every update, so these never change.
    @Test func aBookKeepsItsCover() {
        let picks = [("Emma", "Jane Austen"), ("Walden", "Henry David Thoreau"), ("Dracula", "Bram Stoker"), ("Book 1", ""), ("Book 2", "")].map { CoverDesign.pick(title: $0.0, author: $0.1) }
        #expect(picks == [7, 5, 6, 9, 0])
        let many = Set((0..<500).map { CoverDesign.pick(title: "Book \($0)", author: "") })
        #expect(many == Set(0..<CoverDesign.count) && CoverDesign.count == 14)
    }
}

@Suite struct Calendars {
    @Test func everyMonthHasItsOwnLength() {
        for (month, length) in zip(1...12, [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]) {
            #expect(Day(year: 2026, month: month, day: length) != nil)
            #expect(Day(year: 2026, month: month, day: length + 1) == nil)
        }
        #expect(Day(year: 2028, month: 2, day: 30) == nil)
        #expect(Day("2000-02-29") != nil && Day("1900-02-29") == nil)
        for (year, month, number) in [(0, 1, 1), (10_000, 1, 1), (2026, 0, 1), (2026, 13, 1), (2026, 1, 0)] { #expect(Day(year: year, month: month, day: number) == nil) }
        #expect(Day(year: 1, month: 1, day: 1) != nil && Day(year: 9999, month: 12, day: 31) != nil)
    }

    @Test func daysAreCountedLikeACalendarDoes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let start = day("1899-12-31")
        for other in ["1900-02-28", "1900-03-01", "1999-12-31", "2000-02-29", "2000-03-01", "2026-12-20", "2100-03-01", "2400-02-29", "2400-03-01", "2401-01-01"].map(day) {
            #expect(start.days(until: other) == calendar.dateComponents([.day], from: start.date(calendar: calendar), to: other.date(calendar: calendar)).day)
        }
        #expect(day("2026-01-02").days(until: day("2026-01-01")) == -1)
    }

    @Test func theFirstAndLastMonthsAreTheEnd() {
        #expect(day("0001-01-15").addingMonths(-1) == day("0001-01-01"))
        #expect(day("9999-12-15").addingMonths(1) == day("9999-12-01"))
        #expect(day("9999-11-15").addingMonths(1) == day("9999-12-01"))
        #expect(!(day("2026-01-01") < day("2026-01-01")))
        #expect(day("0987-01-02").description == "0987-01-02")
    }

    @Test func aDayIsShownAtNoon() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        #expect(calendar.component(.hour, from: day("2026-07-12").date(calendar: calendar)) == 12)
    }
}

@Suite struct ListFiles {
    /// So that two copies of the same books are the same file.
    @Test func aCopyIsAlwaysWrittenInTheSameOrder() throws {
        let text = String(decoding: try LibraryFile.encode(Library(books: [Book(title: "Emma", author: "Jane Austen", pages: 474, shelf: .reading, page: 5)])), as: UTF8.self)
        let places = ["added", "author", "page\"", "pages", "shelf", "title", "goal", "version"].map { text.range(of: "\"" + $0)?.lowerBound }
        #expect(places.allSatisfy { $0 != nil } && places.compactMap { $0 } == places.compactMap { $0 }.sorted())
    }

    @Test func rowsWithQuotesAndEveryKindOfLineEnd() {
        #expect(CSV.rows("a,b\rc,d\r") == [["a", "b"], ["c", "d"]])
        #expect(CSV.rows("a,b\r\nc,d") == [["a", "b"], ["c", "d"]])
        #expect(CSV.rows("a\n\n\nb\n") == [["a"], ["b"]])
        #expect(CSV.rows("a,\"b\"") == [["a", "b"]])
        #expect(CSV.rows("a,\"b\"\"\"") == [["a", "b\""]])
        #expect(CSV.rows("a,") == [["a", ""]])
        #expect(CSV.rows(",\n") == [["", ""]])
        #expect(CSV.rows("a\r") == [["a"]])
        #expect(CSV.rows("\"a\rb\"\r") == [["a\rb"]])
        #expect(CSV.rows("a") == [["a"]])
        #expect(CSV.rows("").isEmpty)
    }

    @Test func shortRowsMissingTitlesAndDates() throws {
        let list = try GoodreadsList(Data("Title,Exclusive Shelf,Date Added,Author\n,read,2026/01/02,X\nEmma,currently-reading,2026/03/04\nWalden,to-read,2026/03/05\nDune,read,2026/03/06,Frank  Herbert\n".utf8), now: at(0))
        #expect(list.books.map(\.title) == ["Emma", "Walden", "Dune"])
        #expect(list.books.map(\.started) == [day("2026-03-04"), nil, nil])
        #expect(list.books.map(\.author) == ["", "", "Frank Herbert"])
        #expect(list.books.map { Day($0.added) } == [day("2026-03-04"), day("2026-03-05"), day("2026-03-06")])
        #expect(try GoodreadsList(Data("Title,Exclusive Shelf\nEmma,read\n".utf8), now: at(0)).books[0].added == at(0))
        #expect(GoodreadsList.withoutSeries("Emma #1") == "Emma #1")
        #expect(throws: GoodreadsList.Problem.notAGoodreadsFile) { try GoodreadsList(Data("Title,Shelf\nEmma,read\n".utf8)) }
    }

    @Test func aSpreadsheetRow() {
        let books = [
            Book(title: "Emma", author: "Jane Austen", pages: 474, shelf: .finished, page: 474, finishes: [Finish(day: day("2026-07-12"))], added: day("2026-07-01").date()),
            Book(title: "A\"B", author: "C\nD", shelf: .wantToRead, added: day("2026-07-02").date()),
        ]
        let text = String(decoding: Library(books: books).spreadsheet(), as: UTF8.self)
        #expect(text.contains("\r\nEmma,Jane Austen,,474,read,2026/07/12,0,1,2026/07/01,,\r\n"))
        #expect(text.contains("\"A\"\"B\",\"C\nD\",,,to-read,,0,0,2026/07/02,,\r\n"))
    }
}

@Suite struct Order {
    private func book(_ title: String, _ shelf: Shelf, started: String? = nil, finished: [String?] = [], added: Double = 0) -> Book {
        Book(title: title, author: "A", pages: 100, shelf: shelf, started: started.map(day), finishes: finished.map { Finish(day: $0.map(day)) }, added: at(added))
    }

    @Test func eachListIsNewestFirst() {
        let library = Library(books: [
            book("R old", .reading, started: "2026-01-01", added: 9), book("R new", .reading, started: "2026-02-01"), book("R new, added later", .reading, started: "2026-02-01", added: 5),
            book("R no date", .reading, added: 1), book("W old", .wantToRead), book("W new", .wantToRead, added: 3),
        ])
        #expect(library.reading.map(\.title) == ["R no date", "R new, added later", "R new", "R old"])
        #expect(library.wantToRead.map(\.title) == ["W new", "W old"])
        #expect(library.search("r").map(\.title) == ["R new", "R new, added later", "R no date", "R old", "W new", "W old"].filter { $0.contains("R") || $0.contains("r") })
    }

    @Test func booksOfTheSameDayStandInTheOrderTheyWereAdded() {
        let library = Library(books: [
            book("No date, first", .finished, finished: [nil], added: 1), book("First", .finished, finished: ["2026-05-01"], added: 2),
            book("Second", .finished, finished: ["2026-05-01"], added: 3), book("No date, second", .finished, finished: [nil], added: 4),
            book("Earlier", .finished, finished: ["2026-04-30"], added: 5),
        ])
        #expect(library.stack.map(\.book.title) == ["Second", "First", "Earlier", "No date, second", "No date, first"])
        #expect(Set(library.stack.map(\.id)).count == 5)
    }

    @Test func theDatesOfOneBookAreSortedOldestFirst() throws {
        let one = book("Emma", .finished, finished: ["2025-01-01", "2024-01-01", nil, "2026-01-01", "2024-01-01"])
        var library = Library(books: [one])
        try library.update(one)
        #expect(library.books[0].finishes.map(\.day) == [nil, day("2024-01-01"), day("2024-01-01"), day("2025-01-01"), day("2026-01-01")])
        #expect(library.books[0].latestFinish?.day == day("2026-01-01"))
        for dates in [["2024-01-01", nil], [nil, "2024-01-01"], ["2025-01-01", nil, "2024-01-01", nil], [nil, "2025-01-01", nil, "2024-01-01"]] {
            let mixed = Book(id: one.id, title: "Emma", shelf: .finished, finishes: dates.map { Finish(day: $0.map(day)) })
            try library.update(mixed)
            #expect(library.books[0].finishes.map(\.day) == dates.filter { $0 == nil }.map { _ in nil } + dates.compactMap { $0 }.sorted().map(day))
        }
    }

    @Test func anImportIsNewestFirstWithBooksBeingReadOnTop() {
        let plan = Library().plan(for: [
            book("Undated", .finished, finished: [nil], added: 9), book("Old", .finished, finished: ["2020-01-01"], added: 8), book("Reading", .reading),
            book("New", .finished, finished: ["2026-01-01"]), book("New, added later", .finished, finished: ["2026-01-01"], added: 1), book("", .reading),
        ])
        #expect(plan.readOrReading.map(\.title) == ["Reading", "New, added later", "New", "Old", "Undated"])
        #expect(plan.alreadySaved == 1)
        #expect(plan.fitsFree)
    }

    @Test func aBookInTheListTwiceByNumberComesInOnce() {
        let twice = [Book(title: "Emma", author: "Jane Austen", isbn: "9780306406157", shelf: .wantToRead), Book(title: "Emma (Penguin)", author: "J. Austen", isbn: "9780306406157", shelf: .wantToRead)]
        #expect(Library().plan(for: twice).total == 1)
    }

    @Test func exactlyTenFitForFree() {
        let ten = (1...10).map { book("Read \($0)", .finished, finished: ["2026-01-01"]) }
        #expect(Library().plan(for: ten).fitsFree)
        #expect(!Library().plan(for: ten + [book("Eleven", .reading)]).fitsFree)
        #expect(Library(books: ten + [book("Eleven", .reading)]).plan(for: ten).freeCount == 0)
    }
}

@Suite struct ChangingABook {
    @Test func startingFinishingAndReadingAgain() throws {
        let waiting = Book(title: "Emma", pages: 474, shelf: .wantToRead, page: 7)
        var library = Library(books: [Book(title: "Other", shelf: .wantToRead), waiting])
        try library.finish(waiting.id, on: day("2026-01-01"), stars: 5)
        try library.readAgain(waiting.id, on: day("2026-01-01"))
        #expect(library.book(waiting.id) == waiting)
        try library.start(waiting.id, on: day("2026-02-01"), unlimited: false)
        #expect(library.book(waiting.id)?.started == day("2026-02-01"))
        #expect(library.book(waiting.id)?.page == 0)
        try library.setPage(30, for: waiting.id)
        // A second tap on Start loses nothing.
        try library.start(waiting.id, on: day("2026-03-01"), unlimited: false)
        #expect(library.book(waiting.id)?.page == 30)
        #expect(library.book(waiting.id)?.started == day("2026-02-01"))
        try library.finish(waiting.id, on: day("2026-02-20"), stars: 4)
        #expect(library.book(waiting.id)?.page == 474)
        try library.readAgain(waiting.id, on: day("2026-04-01"))
        #expect(library.book(waiting.id)?.started == day("2026-04-01"))
        try library.finish(waiting.id, on: day("2026-01-05"), stars: nil)
        #expect(library.book(waiting.id)?.finishes.map(\.day) == [day("2026-01-05"), day("2026-02-20")])
        #expect(library.books[0].shelf == .wantToRead)
    }

    @Test func aBookWithNoPageCount() throws {
        let book = Book(title: "Emma", shelf: .reading, page: 12)
        var library = Library(books: [book])
        try library.setPage(99_999, for: book.id)
        #expect(library.books[0].page == 99_999)
        try library.setPage(100_000, for: book.id)
        #expect(library.books[0].page == 99_999)
        try library.setPage(12, for: book.id)
        try library.finish(book.id, on: day("2026-01-01"), stars: nil)
        #expect(library.books[0].page == 12)
    }

    @Test func aShorterBookPullsThePageBack() throws {
        var book = Book(title: "Emma", pages: 474, shelf: .reading, page: 400)
        var library = Library(books: [book])
        book.pages = 300
        try library.update(book)
        #expect(library.books[0].page == 300)
        #expect(throws: LibraryError.unknownBook) { try library.update(Book(title: "B", shelf: .reading)) }
        #expect(throws: LibraryError.unknownBook) { try library.delete(UUID()) }
        #expect(throws: LibraryError.titleMissing) { try library.add(Book(title: " ", shelf: .reading), unlimited: true) }
    }

    @Test func theGoal() {
        #expect([-1, 0, 1, 2, 999, 1000].map { Library(goal: $0).goal } == [1, 1, 1, 2, 999, 999])
        var library = Library()
        #expect(library.goal == 12)
        library.goal = 1
        #expect(library.goal == 1)
        library.goal = 1000
        #expect(library.goal == 999)
    }

    @Test func searchNeedsEveryWord() {
        let library = Library(books: [Book(title: "Jane Eyre", author: "Charlotte Brontë", shelf: .finished), Book(title: "Emma", author: "Jane Austen", shelf: .finished)])
        #expect(library.search("jane bron").map(\.title) == ["Jane Eyre"])
        #expect(library.search("jane").map(\.title) == ["Emma", "Jane Eyre"])
        #expect(library.search("jane zzz").isEmpty)
        #expect(library.search("!").isEmpty)
    }
}

@Suite struct MonthsAndYears {
    private func finished(_ title: String, _ on: String, stars: Int? = nil, pages: Int? = 100, started: String? = nil) -> Book {
        Book(title: title, pages: pages, shelf: .finished, started: started.map(day), finishes: [Finish(day: day(on), stars: stars)], added: at(0))
    }

    @Test func levelBooksAndOddDates() {
        let month = MonthInBooks(day("2026-05-09"), in: Library(books: [
            finished("A", "2026-05-01", stars: 5, pages: 100, started: "2026-05-01"), finished("B", "2026-05-02", stars: 5, pages: 90, started: "2026-05-01"),
            finished("C", "2026-05-03", stars: 1, pages: nil, started: "2026-05-04"), finished("D", "2026-05-04", pages: 80), finished("E", "2026-03-31"),
        ]))
        #expect(month.month == day("2026-05-01"))
        #expect(month.lovedMost?.title == "B" && month.longest?.title == "A")
        #expect(month.fastest?.book.title == "A" && month.fastest?.days == 1)
        #expect(month.pages == 270 && month.count == 4 && month.countBefore == 0)
        #expect(abs((month.averageStars ?? 0) - 11.0 / 3) < 0.001)
        // Being read again, so its start date is about this time and not the last.
        var again = finished("F", "2026-05-01", started: "2026-05-01")
        again.shelf = .reading
        #expect(MonthInBooks(day("2026-05-01"), in: Library(books: [again])).fastest == nil)
    }

    @Test func aYear() {
        let library = Library(books: [finished("Jan", "2026-01-01"), finished("Dec", "2026-12-31", pages: 101), finished("Before", "2025-12-31"), finished("None", "2026-06-01", pages: nil)], goal: 2)
        let year = YearInBooks(2026, in: library)
        #expect(year.year == 2026 && year.goal == 2)
        #expect(year.months.map(\.count) == [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1])
        #expect(year.bands.map(\.book.title) == ["Dec", "None", "Jan"])
        #expect(year.pages == 201 && year.pagesPerBook == 101)
        #expect(year.goalProgress == 1)
        #expect(YearInBooks(2020, in: library).pagesPerBook == nil && YearInBooks(2020, in: library).goalProgress == 0)
        #expect(YearInBooks.years(in: library, current: 2026) == [2026, 2025])
    }

    @Test func aShelfIsFilledToTheLastPoint() {
        #expect(shelves(widths: [49, 49], room: 100, gap: 2) == [0..<2])
        #expect(shelves(widths: [49, 50], room: 100, gap: 2) == [0..<1, 1..<2])
        #expect(shelves(widths: [32, 32, 32], room: 100, gap: 2) == [0..<3])
        #expect(shelves(widths: [32, 32, 33], room: 100, gap: 2) == [0..<2, 2..<3])
        #expect(shelves(widths: [60, 49, 49], room: 100, gap: 2) == [0..<1, 1..<3])
        #expect(shelves(widths: [10], room: 100, gap: 2) == [0..<1])
    }
}
