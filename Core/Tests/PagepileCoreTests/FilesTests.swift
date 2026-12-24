import Foundation
import Testing
@testable import PagepileCore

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

    @Test func refusesFilesItCannotUnderstand() {
        #expect(throws: LibraryFile.Problem.unreadable) { try LibraryFile.decode(Data("hello".utf8)) }
        #expect(throws: LibraryFile.Problem.tooNew) { try LibraryFile.decode(Data("{\"version\":2}".utf8)) }
    }
}
