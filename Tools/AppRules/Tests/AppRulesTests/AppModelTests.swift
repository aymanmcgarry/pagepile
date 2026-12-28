import BookstrataCore
import Foundation
import Testing
@testable import AppRules

/// A whole second, because that is what gets saved.
private let noon = Date(timeIntervalSince1970: 1_790_000_000)
private func finished(_ number: Int, note: String? = nil) -> Book {
    Book(title: "Read \(number)", author: "A", pages: 300, shelf: .finished, finishes: [Finish(day: Day(year: 2026, month: 1, day: 1 + number % 28))], added: noon, note: note)
}
private func wanted(_ title: String) -> Book { Book(title: title, author: "B", shelf: .wantToRead, added: noon) }

/// A folder of its own for each test, and a way to open the app again on what was saved.
@MainActor private final class Phone {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    var file: LibraryFile { LibraryFile(url: folder.appending(path: "library.json")) }

    func open(_ library: Library? = nil, unlimited: Bool = false, unreadable: Bool = false, full: Bool = false) throws -> AppModel {
        if let library { try file.save(library) }
        let file = full ? LibraryFile(url: URL(filePath: "/dev/null/library.json")) : file
        return AppModel(library: unreadable ? Library() : try self.file.load(), file: file, unreadable: unreadable, store: Store(unlimited: unlimited), photos: PhotoFolder(folder: folder), catalog: nil)
    }
    func saved() throws -> Library { try file.load() }
}

/// These share the settings of one pretend phone, so they run one after the other.
@Suite(.serialized) @MainActor struct AppRules {
    init() {
        for key in ["stackStyle", "booksFinishedHere", "pricePageSeen", "halfTypedBook"] { UserDefaults.standard.removeObject(forKey: key) }
    }

    private func full(_ count: Int = 10) -> Library { Library(books: (0..<count).map { finished($0) }) }

    // MARK: The free limit, on every way in

    @Test func aGoodreadsListBringsOnlyWhatFitsForFree() throws {
        for used in [0, 4, 10] {
            let phone = Phone()
            let model = try phone.open(full(used))
            let list = (100..<243).map { finished($0) } + [wanted("W1"), wanted("W2")]
            #expect(model.finish(.bring(model.library.plan(for: list))))
            #expect(model.library.freeBooksUsed == 10)
            #expect(model.library.wantToRead.count == 2)
            #expect(try phone.saved() == model.library)
        }
        let model = try Phone().open(full(4), unlimited: true)
        #expect(model.finish(.bring(model.library.plan(for: (100..<243).map { finished($0) }))))
        #expect(model.library.books.count == 147)
    }

    @Test func bookElevenIsRefusedAddedOrStarted() throws {
        var library = full()
        let waiting = wanted("The Odyssey")
        try library.add(waiting, unlimited: false)
        let model = try Phone().open(library)
        #expect(!model.hasRoom)
        #expect(!model.finish(.start(waiting)))
        #expect(model.problem == "Your 10 free books are used.")
        #expect(!model.finish(.add(Book(title: "Eleven", shelf: .reading))))
        #expect(model.library == library)
        #expect(model.finish(.add(wanted("Another one"))))
        model.store.unlimited = true
        #expect(model.hasRoom)
        #expect(model.finish(.start(waiting)))
        #expect(model.library.book(waiting.id)?.started == Day("2026-12-20"))
        #expect(model.finish(.add(Book(title: "Twelve", shelf: .reading))))
    }

    @Test func aStyleOrAMonthChangesNoBooks() throws {
        let library = full(3)
        let model = try Phone().open(library)
        for one in [Waiting.style(.bookshelf), .month(Day("2026-01-01")!), .firstResult] { #expect(model.finish(one)) }
        #expect(model.library == library)
        #expect(model.style == .bands)
        model.store.unlimited = true
        #expect(model.style == .bookshelf)
        model.use(.loosePile)
        #expect(try Phone().open(unlimited: true).style == .loosePile)
        #expect(try Phone().open().style == .bands)
    }

    @Test func theCountOfFreeBooks() throws {
        #expect(try Phone().open(full(3)).freeCount == "3 of 10 free books used")
        #expect(try Phone().open(full(10)).freeCount == "10 of 10 free books used")
        #expect(try !Phone().open(full(10)).isPastFree)
        #expect(try Phone().open(full(11)).freeCount == "Your 10 free books are used.")
        #expect(try Phone().open(full(11)).isPastFree)
        #expect(try Phone().open(full(11), unlimited: true).freeCount == nil)
        #expect(try !Phone().open(full(11), unlimited: true).isPastFree)
    }

    // MARK: Saving

    @Test func aChangeIsSavedOrUndone() throws {
        let phone = Phone()
        let book = Book(title: "Emma", pages: 474, shelf: .reading, page: 100)
        let model = try phone.open(Library(books: [book]))
        #expect(model.change { try $0.setPage(90, for: book.id) })
        #expect(model.problem == nil)
        #expect(try phone.saved().book(book.id)?.page == 90)

        let noSpace = try phone.open(full: true)
        #expect(!noSpace.change { try $0.setPage(95, for: book.id) })
        #expect(noSpace.library.book(book.id)?.page == 90)
        #expect(noSpace.problem == "That didn’t save. Your iPhone may be out of space.")
        #expect(!model.change { try $0.setPage(5, for: UUID()) })
        #expect(model.problem == "That book isn’t here any more.")
        #expect(!model.finish(.add(wanted(""))))
        #expect(model.problem == "Give the book a title first.")
        #expect(try phone.saved().books.count == 1)
    }

    @Test func deletingABookTakesItsPhoto() throws {
        let phone = Phone()
        var book = finished(1), other = finished(2)
        (book.photo, other.photo) = ("a.jpg", "b.jpg")
        let model = try phone.open(Library(books: [book, other]))
        model.photos.kept = ["a.jpg": Data([1]), "b.jpg": Data([2])]
        model.delete(book)
        #expect(try phone.saved().books.map(\.id) == [other.id])
        #expect(model.photos.kept.keys.sorted() == ["b.jpg"])
        // A book that couldn't be deleted keeps its photo.
        let noSpace = try phone.open(full: true)
        noSpace.photos.kept = ["b.jpg": Data([2])]
        noSpace.delete(other)
        #expect(noSpace.library.books.count == 1)
        #expect(noSpace.photos.kept.count == 1)
    }

    @Test func deletingEverythingLeavesNothing() throws {
        let phone = Phone()
        let model = try phone.open(full(3), unreadable: true)
        #expect(model.savedBooksAreUnreadable)
        model.change { $0.goal = 30 }
        model.photos.kept = ["a.jpg": Data([1])]
        Draft(title: "Half").keep()
        model.deleteEverything()
        #expect(model.library == Library())
        #expect(!model.savedBooksAreUnreadable)
        #expect(model.photos.kept.isEmpty)
        #expect(Draft.kept == nil)
        #expect(try phone.saved() == Library())
        #expect(model.problem == nil)
    }

    @Test func booksThatCannotBeDeletedStay() throws {
        let phone = Phone()
        // A folder nobody may change, as when the phone refuses.
        let model = try phone.open(full(3))
        model.photos.kept = ["a.jpg": Data([1])]
        let stuck = AppModel(library: model.library, file: LibraryFile(url: URL(filePath: "/proc/version")), store: Store(), photos: model.photos, catalog: nil)
        stuck.deleteEverything()
        #expect(stuck.problem == "Your books couldn’t be deleted. Try again.")
        #expect(stuck.library.books.count == 3)
        #expect(model.photos.kept.count == 1)
    }

    @Test func openingTheApp() throws {
        let phone = Phone()
        let empty = AppModel.launch(from: phone.folder)
        #expect(empty.library == Library())
        #expect(!empty.savedBooksAreUnreadable && !empty.ratingIsDue)
        // Without this the app hears nothing from Apple about the plan.
        #expect(empty.store.isListening)
        empty.finish(.add(finished(1)))
        #expect(AppModel.launch(from: phone.folder).library == empty.library)
        for name in ["library.json", "library.json.previous"] { try Data("broken".utf8).write(to: phone.folder.appending(path: name)) }
        let damaged = AppModel.launch(from: phone.folder)
        #expect(damaged.savedBooksAreUnreadable && damaged.library.books.isEmpty)
        #expect(damaged.store.isListening)
    }

    // MARK: Copies and lists

    @Test func aSavedCopyBringsEverythingBack() throws {
        var library = full(14)
        var photographed = finished(50, note: "Lent by Ana")
        photographed.photo = "c.jpg"
        photographed.otherPages = 200
        try library.add(photographed, unlimited: true)
        let old = try Phone().open(library)
        old.photos.kept = ["c.jpg": Data([3]), "stray.jpg": Data([4])]
        let copy = try old.savedCopy()

        // On a new phone, past the free limit: they were the reader's own books.
        let phone = Phone()
        let new = try phone.open(Library(books: [finished(0)]))
        new.open(savedCopy: copy)
        #expect(new.problem == "14 books are back.")
        #expect(new.library.books.count == 15)
        #expect(try phone.saved().book(photographed.id) == library.book(photographed.id))
        #expect(new.photos.kept == ["c.jpg": Data([3])])
        new.open(savedCopy: copy)
        #expect(new.problem == "Every book in that copy is already here.")
        #expect(new.library.books.count == 15)
        new.delete(photographed)
        new.open(savedCopy: copy)
        #expect(new.problem == "1 book is back.")
    }

    @Test func aCopyReplacesBooksThatCannotBeRead() throws {
        let copy = try Phone().open(Library(books: full(12).books, goal: 30)).savedCopy()
        let phone = Phone()
        let model = try phone.open(unreadable: true)
        model.open(savedCopy: copy)
        #expect(!model.savedBooksAreUnreadable)
        #expect(model.library.books.count == 12)
        #expect(try phone.saved().goal == 30)
    }

    @Test func aBadCopyOrAFullPhoneChangesNothing() throws {
        let model = try Phone().open(full(2), unreadable: true)
        model.open(savedCopy: Data("hello".utf8))
        #expect(model.problem == "That file isn’t a copy of your books.")
        model.open(savedCopy: Data(#"{"version":2}"#.utf8))
        #expect(model.problem == "That copy was made by a newer version of the app. Update the app, then try again.")
        #expect(model.savedBooksAreUnreadable)

        var book = finished(1)
        book.photo = "a.jpg"
        let old = try Phone().open(Library(books: [book]))
        old.photos.kept = ["a.jpg": Data([1])]
        let copy = try old.savedCopy()
        model.photos.isFull = true
        model.open(savedCopy: copy)
        #expect(model.savedBooksAreUnreadable)
        #expect(model.problem == "That didn’t save. Your iPhone may be out of space.")
        let new = try Phone().open()
        new.photos.isFull = true
        new.open(savedCopy: copy)
        #expect(new.library.books.isEmpty)
        #expect(new.problem == "That didn’t save. Your iPhone may be out of space.")
    }

    @Test func aGoodreadsFileIsReadOrExplained() throws {
        let model = try Phone().open()
        let header = "Title,Author,Exclusive Shelf\n"
        let found = try #require(model.goodreads(Data((header + "Emma,Jane Austen,read\nWalden,Thoreau,to-read\nDune,Herbert,dnf\n").utf8)))
        #expect(found.plan.readOrReading.map(\.title) == ["Emma"])
        #expect(found.plan.wantToRead.map(\.title) == ["Walden"])
        #expect(found.otherShelves == 1)
        #expect(model.library.books.isEmpty)
        #expect(model.problem == nil)
        for (file, words) in [
            (nil, "That file didn’t open."), (Data(header.utf8), "That file has no books in it."),
            (Data("a,b\n1,2\n".utf8), "That isn’t a Goodreads file. Look for goodreads_library_export.csv."),
        ] as [(Data?, String)] {
            #expect(model.goodreads(file) == nil)
            #expect(model.problem == words)
        }
        #expect(model.goodreads(Data((header + "Emma,Jane Austen,read\n").utf8))?.plan.total == 1)
        model.finish(.bring(found.plan))
        #expect(model.goodreads(Data((header + "Emma,Jane Austen,read\n").utf8)) == nil)
        #expect(model.problem == "Every book in that file is already here.")
    }

    // MARK: Results, rating and the price page

    @Test func theRatingIsAskedAfterTheSecondTenthAndThirtiethBook() throws {
        let model = try Phone().open()
        let asked = (1...35).filter { _ in model.finishedReading(); return model.ratingIsDue }
        #expect(asked == [2, 10, 30])
        #expect(model.results == 35)
        model.finishedReading()
        model.gotAResult()
        #expect(!model.ratingIsDue)
        #expect(model.results == 37)
    }

    @Test func thePriceIsNewsOnce() throws {
        let model = try Phone().open()
        #expect(model.priceIsNews)
        model.store.unlimited = true
        #expect(!model.priceIsNews)
        model.store.unlimited = false
        model.sawThePrice()
        #expect(!model.priceIsNews)
        #expect(try !Phone().open().priceIsNews)
    }

    @Test func eachWaitingThingKnowsItsBook() {
        let book = wanted("Emma")
        let plan = Library().plan(for: [book])
        #expect([Waiting.add(book), .start(book), .bring(plan), .style(.bookshelf), .month(Day("2026-01-01")!), .firstResult].map(\.id)
            == [book.id.uuidString, book.id.uuidString, "bring", "bookshelf", "2026-01-01", "firstResult"])
        #expect(Waiting.add(book).book == book)
        #expect(Waiting.start(book).book == book)
        #expect(Waiting.bring(plan).book == nil)
    }

    // MARK: Typing a book in

    @Test func aDraftBecomesTheBookThatWasTyped() {
        var draft = Draft(title: "  ")
        #expect(!draft.isComplete)
        draft = Draft(title: " Emma ")
        #expect(draft.isComplete)
        (draft.author, draft.pages, draft.cover, draft.photo) = ("Jane Austen", "474", 3, "a.jpg")
        let book = draft.book(isbn: "9780306406157")
        #expect([book.title, book.author, book.isbn, book.photo] == ["Emma", "Jane Austen", "9780306406157", "a.jpg"])
        #expect([book.pages, book.cover] == [474, 3])
        #expect(book.shelf == .wantToRead)
        var again = Draft(book)
        #expect(again == { var same = draft; same.title = "Emma"; return same }())
        again.pages = ""
        #expect(again.book().pages == nil)
        #expect(Draft(again.book()).pages == "")
        again.keep()
        #expect(Draft.kept == again)
        Draft.forget()
        #expect(Draft.kept == nil)
    }
}
