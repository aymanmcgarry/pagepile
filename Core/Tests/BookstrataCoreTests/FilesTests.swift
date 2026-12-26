import Foundation
import Testing
@testable import BookstrataCore

private let header = "Book Id,Title,Author,Author l-f,Additional Authors,ISBN,ISBN13,My Rating,Average Rating,Publisher,Binding,Number of Pages,Year Published,Original Publication Year,Date Read,Date Added,Bookshelves,Bookshelves with positions,Exclusive Shelf,My Review,Spoiler,Private Notes,Read Count,Owned Copies\n"
private func row(_ title: String, shelf: String, read: String = "", added: String = "2025/01/02", rating: Int = 0, pages: String = "300", isbn13: String = "") -> String {
    "1,\"\(title)\",Jane  Austen,\"Austen, Jane\",,\"=\"\"\"\"\",\"=\"\"\(isbn13)\"\"\",\(rating),4.10,Penguin,Paperback,\(pages),2003,1813,\(read),\(added),,,\(shelf),\"Good, \"\"really\"\"\nsecond line\",,,1,0\n"
}
private func list(_ rows: String...) throws -> GoodreadsList { try GoodreadsList(Data((header + rows.joined()).utf8)) }

@Suite struct Goodreads {
    @Test func readsARealLookingExport() throws {
        let result = try list(
            row("Pride and Prejudice", shelf: "read", read: "2026/01/18", rating: 5, pages: "432", isbn13: "9780306406157"),
            row("The Way of Kings (The Stormlight Archive, #1)", shelf: "currently-reading"),
            row("Walden", shelf: "to-read", pages: ""), row("Ulysses", shelf: "did-not-finish")
        )
        #expect(result.books.map(\.title) == ["Pride and Prejudice", "The Way of Kings", "Walden"])
        #expect(result.books.map(\.shelf) == [.finished, .reading, .wantToRead])
        #expect(result.otherShelves == 1)
        let first = result.books[0]
        #expect(first.author == "Jane Austen")
        #expect(first.isbn == "9780306406157")
        #expect(first.finishes == [Finish(day: Day("2026-01-18"), stars: 5)])
        #expect(result.books[2].pages == nil)
    }

    @Test func readBooksWithNoDateOrRatingStillComeIn() throws {
        #expect(try list(row("Emma", shelf: "read")).books[0].finishes == [Finish(day: nil, stars: nil)])
    }

    @Test func windowsLineEndingsAndByteOrderMark() throws {
        let text = "\u{FEFF}" + (header + row("Emma", shelf: "read")).replacingOccurrences(of: "\n", with: "\r\n")
        #expect(try GoodreadsList(Data(text.utf8)).books.count == 1)
    }

    @Test func saysWhenItIsTheWrongFile() {
        #expect(throws: GoodreadsList.Problem.notAGoodreadsFile) { try GoodreadsList(Data("Name,Phone\nA,1\n".utf8)) }
        #expect(throws: GoodreadsList.Problem.notAGoodreadsFile) { try GoodreadsList(Data()) }
        #expect(throws: GoodreadsList.Problem.empty) { try GoodreadsList(Data(header.utf8)) }
    }

    @Test func keepsBracketsThatAreNotASeries() {
        #expect(GoodreadsList.withoutSeries("Emma (Penguin Classics)") == "Emma (Penguin Classics)")
        #expect(GoodreadsList.withoutSeries("(#1)") == "(#1)")
    }

    @Test func freeImportBringsTheNewestTenAndTheWholeList() {
        let read = (1...12).map { Book(title: "Read \($0)", shelf: .finished, finishes: [Finish(day: Day(year: 2020 + $0, month: 1, day: 1))]) }
        let want = (1...15).map { Book(title: "Want \($0)", shelf: .wantToRead) }
        var library = Library()
        let plan = library.plan(for: read + want)
        #expect(plan.total == 27 && plan.freeCount == 10 && !plan.fitsFree)
        var paid = library
        library.bring(plan, unlimited: false)
        #expect(library.freeBooksUsed == 10 && library.wantToRead.count == 15)
        #expect(library.stack.last?.book.title == "Read 3")
        paid.bring(plan, unlimited: true)
        #expect(paid.books.count == 27)
    }

    @Test func importingNeverGoesPastTheFreeBooksAlreadyUsed() {
        func read(_ numbers: ClosedRange<Int>, _ name: String) -> [Book] {
            numbers.map { Book(title: "\(name) \($0)", shelf: .finished, finishes: [Finish(day: Day(year: 2000 + $0, month: 1, day: 1))]) }
        }
        var library = Library()
        library.bring(library.plan(for: read(1...7, "Own")), unlimited: false)
        #expect(library.freeBooksUsed == 7)
        let plan = library.plan(for: read(1...12, "Listed"))
        #expect(plan.freeCount == 3)
        library.bring(plan, unlimited: false)
        #expect(library.freeBooksUsed == 10 && library.books.count == 10)
        library.bring(library.plan(for: read(1...5, "More")), unlimited: false)
        #expect(library.freeBooksUsed == 10 && library.books.count == 10)
    }

    @Test func importingTwiceAddsNothing() {
        let books = [Book(title: "Emma", author: "Jane Austen", shelf: .finished, finishes: [Finish(day: nil)]), Book(title: "EMMA", author: "Jane Austen", shelf: .wantToRead)]
        var library = Library()
        library.bring(library.plan(for: books), unlimited: false)
        #expect(library.books.count == 1)
        let again = library.plan(for: books)
        #expect(again.total == 0 && again.alreadySaved == 2)
    }

    @Test func aBigListIsQuick() {
        let books = (1...5000).map { Book(title: "Book \($0)", author: "Author \($0)", shelf: .finished, finishes: [Finish(day: Day("2020-01-01"))]) }
        let clock = ContinuousClock()
        var library = Library()
        let time = clock.measure { library.bring(library.plan(for: books), unlimited: true); _ = library.stack }
        #expect(library.books.count == 5000)
        #expect(time < .seconds(5))
    }
}

@Suite struct Saving {
    private func file() -> LibraryFile {
        LibraryFile(url: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("library.json"))
    }
    private let one = Library(books: [Book(title: "Emma", author: "Jane Austen", pages: 474, shelf: .finished, finishes: [Finish(day: Day("2026-07-12"), stars: 4)], added: Date(timeIntervalSince1970: 1_700_000_000))], goal: 20)

    @Test func startsEmptyAndComesBackTheSame() throws {
        let file = file()
        #expect(try file.load() == Library())
        try file.save(one)
        #expect(try file.load() == one)
    }

    @Test func aDamagedFileFallsBackToTheSaveBefore() throws {
        let file = file()
        try file.save(one)
        var two = one
        two.goal = 30
        try file.save(two)
        try Data("{broken".utf8).write(to: file.url)
        #expect(try file.load() == one)
        // Saving over a damaged file must not lose the good copy.
        try file.save(two)
        try Data("{broken".utf8).write(to: file.url)
        #expect(try file.load() == one)
    }

    @Test func erasingLeavesNoCopyBehind() throws {
        let file = file()
        try file.erase()
        try file.save(one)
        try file.save(one)
        try file.erase()
        #expect(try file.load() == Library())
        #expect(try FileManager.default.contentsOfDirectory(atPath: file.url.deletingLastPathComponent().path).isEmpty)
    }

    /// Every version of the app must open what the versions before it saved. Add a new file here when the format changes, and keep the old ones.
    @Test(arguments: [
        #"{"library":{"books":[{"added":"2023-11-14T22:13:20Z","author":"Jane Austen","cover":3,"finishes":[{"day":"2026-07-12","stars":4}],"id":"6B1D3C0E-1111-4A2B-8C3D-000000000001","page":0,"pages":474,"shelf":"finished","title":"Emma"}],"goal":20},"version":1}"#,
        #"{"library":{"books":[{"added":"2023-11-14T22:13:20Z","author":"Jane Austen","cover":3,"finishes":[{"day":"2026-07-12","stars":4}],"id":"6B1D3C0E-1111-4A2B-8C3D-000000000001","note":"Lent by Ana","otherMinutes":695,"otherPages":232,"page":0,"pages":474,"shelf":"finished","title":"Emma"}],"goal":20},"version":1}"#,
    ])
    func opensWhatEarlierVersionsSaved(text: String) throws {
        let file = file()
        try FileManager.default.createDirectory(at: file.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file.url)
        let library = try file.load()
        #expect(library.goal == 20)
        #expect(library.books.map(\.title) == ["Emma"])
        #expect(library.books[0].finishes == [Finish(day: Day("2026-07-12"), stars: 4)])
        // Saving it again and opening it loses nothing.
        try file.save(library)
        #expect(try file.load() == library)
    }

    @Test func theNoteAndTheOtherCopiesAreSaved() throws {
        let book = Book(title: "Emma", pages: 474, shelf: .reading, page: 20, note: "  Chapter 3 is the best.\n\nAsk Ana. \n", otherPages: 232, otherMinutes: 695)
        #expect(book.note == "Chapter 3 is the best.\n\nAsk Ana.")
        #expect(Book(title: "Emma", shelf: .reading, note: " \n").note == nil)
        let file = file()
        try file.save(Library(books: [book]))
        let back = try #require(try file.load().books.first)
        #expect(back.note == book.note && back.otherPages == 232 && back.otherMinutes == 695)
        #expect(try LibraryFile.decode(try LibraryFile.encode(Library(books: [book]))).books[0].note == book.note)
    }

    @Test func theFileOnThePhoneCarriesItsVersion() throws {
        let file = file()
        try file.save(one)
        let saved = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: file.url)) as? [String: Any])
        #expect(saved["version"] as? Int == 1)
    }

    @Test func aSavedCopyCarriesTheCoverPhotos() throws {
        let photos = ["a.jpg": Data([1, 2, 3])]
        let copy = try LibraryFile.open(try LibraryFile.encode(one, photos: photos))
        #expect(copy.library == one && copy.photos == photos)
        #expect(try LibraryFile.open(try LibraryFile.encode(one)).photos.isEmpty)
    }

    @Test func aSaveThatFailsLeavesTheBooksThatWereThere() throws {
        let file = file()
        try file.save(one)
        // A folder in the way stops the save, as a full phone does.
        let previous = file.url.appendingPathExtension("previous")
        try FileManager.default.createDirectory(at: previous.appendingPathComponent("full"), withIntermediateDirectories: true)
        #expect(throws: (any Error).self) { try file.save(Library()) }
        #expect(try file.load() == one)
    }

    @Test func refusesFilesItCannotUnderstand() {
        #expect(throws: LibraryFile.Problem.unreadable) { try LibraryFile.decode(Data("hello".utf8)) }
        #expect(throws: LibraryFile.Problem.tooNew) { try LibraryFile.decode(Data("{\"version\":2}".utf8)) }
    }
}

@Suite struct Spreadsheets {
    @Test func everyBookComesBackFromTheSpreadsheet() throws {
        let day = try #require(Day("2026-02-03"))
        let books = [
            Book(title: "Emma, or \"the match\"\nmaker", author: "Zoë Ünal", pages: 474, isbn: "9780306406157", shelf: .finished,
                 finishes: [Finish(day: Day("2025-01-02"), stars: 2), Finish(day: Day("2026-07-12"), stars: 4)], added: day.date()),
            Book(title: "百年孤独", author: "", shelf: .wantToRead, added: day.date()),
            Book(title: "Dubliners", author: "James Joyce", pages: 207, shelf: .reading, page: 31, added: day.date(), note: "Read \"The Dead\", slowly\nTwice"),
        ]
        let sheet = Library(books: books).spreadsheet()
        let back = try GoodreadsList(sheet).books
        #expect(back.map(\.title) == books.map(\.title))
        #expect(back.map(\.author) == books.map(\.author))
        #expect(back.map(\.shelf) == books.map(\.shelf))
        #expect(back.map(\.pages) == books.map(\.pages))
        #expect(back[0].isbn == "9780306406157")
        #expect(back.map(\.note) == books.map(\.note))
        #expect(back[0].finishes == [Finish(day: Day("2026-07-12"), stars: 4)])
        let rows = CSV.rows(String(decoding: sheet, as: UTF8.self))
        #expect(rows[1][7] == "2" && rows[3][9] == "31")
        #expect(rows.allSatisfy { $0.count == rows[0].count })
    }
}
