import Foundation
import Observation
import BookstrataCore

/// What the reader was doing when they reached something paid. It is finished for them after they pay.
enum Waiting: Identifiable {
    case add(Book)
    case start(Book)
    case bring(Library.ImportPlan)
    case style(StackStyle)
    /// The 1st of the month they wanted to see.
    case month(Day)
    /// Nothing is waiting. The price page shows by itself once ever, after the reader's first result.
    case firstResult

    var id: String {
        switch self {
        case .add(let book), .start(let book): book.id.uuidString
        case .bring: "bring"
        case .style(let style): style.rawValue
        case .month(let month): month.description
        case .firstResult: "firstResult"
        }
    }

    var book: Book? {
        switch self {
        case .add(let book), .start(let book): book
        case .bring, .style, .month, .firstResult: nil
        }
    }
}

@MainActor @Observable
final class AppModel {
    private(set) var library: Library
    private(set) var savedBooksAreUnreadable: Bool
    /// A plain sentence to show the reader when something failed.
    var problem: String?
    /// The screens that can show `problem`, the one on top last.
    var openScreens: [UUID] = []

    let store: Store
    let photos: PhotoFolder
    let catalog: Catalog?
    private let file: LibraryFile?
    /// The stack style the reader picked. It is kept when a plan ends, and comes back with it.
    private var chosenStyle = StackStyle(rawValue: UserDefaults.standard.string(forKey: AppModel.styleKey) ?? "") ?? .bands
    private static let styleKey = "stackStyle"
    private static let finishedKey = "booksFinishedHere"
    private static let priceSeenKey = "pricePageSeen"
    /// Counts up when the reader gets something done: a page moved on, or a finished book on the stack. My stack watches it.
    private(set) var results = 0
    /// This result is also a good moment for Apple's rating question.
    private(set) var ratingIsDue = false

    init(library: Library, file: LibraryFile?, unreadable: Bool = false, store: Store, photos: PhotoFolder, catalog: Catalog?) {
        self.library = library
        self.file = file
        self.savedBooksAreUnreadable = unreadable
        self.store = store
        self.photos = photos
        self.catalog = catalog
    }

    static func launch() -> AppModel {
        let folder = URL.applicationSupportDirectory.appending(path: "Bookstrata", directoryHint: .isDirectory)
        let photos = PhotoFolder(folder: folder.appending(path: "covers", directoryHint: .isDirectory))
        let catalog = Bundle.main.path(forResource: "catalog", ofType: "sqlite").flatMap { try? Catalog(path: $0) }
        #if DEBUG
        if let demo = Demo.requested {
            let store = Store(unlimited: demo.unlimited)
            if !demo.unlimited { store.listen() }
            return AppModel(library: demo.library, file: nil, store: store, photos: photos, catalog: catalog)
        }
        #endif
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "startOver") {
            try? FileManager.default.removeItem(at: folder)
            UserDefaults.standard.removeObject(forKey: "opened")
            UserDefaults.standard.removeObject(forKey: AppModel.styleKey)
            UserDefaults.standard.removeObject(forKey: AppModel.finishedKey)
            UserDefaults.standard.removeObject(forKey: AppModel.priceSeenKey)
            Draft.forget()
        }
        if UserDefaults.standard.bool(forKey: "damaged") {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for name in ["library.json", "library.json.previous"] { try? Data("broken".utf8).write(to: folder.appending(path: name)) }
        }
        // Nothing can be saved here, as on a phone with no space left.
        let file = LibraryFile(url: UserDefaults.standard.bool(forKey: "noSpace") ? URL(filePath: "/dev/null/library.json") : folder.appending(path: "library.json"))
        #else
        let file = LibraryFile(url: folder.appending(path: "library.json"))
        #endif
        let store = Store()
        store.listen()
        do {
            return AppModel(library: try file.load(), file: file, store: store, photos: photos, catalog: catalog)
        } catch {
            return AppModel(library: Library(), file: file, unreadable: true, store: store, photos: photos, catalog: catalog)
        }
    }

    var today: Day {
        #if DEBUG
        if let pretend = Demo.today { return pretend }
        #endif
        return Day(Date())
    }
    var unlimited: Bool { store.unlimited }
    var style: StackStyle { StackStyle.shown(chosen: chosenStyle, unlimited: unlimited) }

    func use(_ style: StackStyle) {
        chosenStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: AppModel.styleKey)
    }

    var hasRoom: Bool { library.hasRoom(unlimited: unlimited) }

    /// After a plan ends there can be more books than the free ones, and "13 finished, 10 of 10 used" would read like a mistake.
    var isPastFree: Bool { !unlimited && library.freeBooksUsed > Library.freeBooks }

    /// "3 of 10 free books used", or nil once unlimited.
    var freeCount: String? {
        if isPastFree { return String(localized: "Your 10 free books are used.") }
        return unlimited ? nil : String(localized: "\(min(library.freeBooksUsed, Library.freeBooks)) of \(Library.freeBooks) free books used")
    }

    /// Makes a change and saves it. The change is undone when it cannot be saved.
    /// Returns false when nothing changed.
    @discardableResult
    func change(_ edit: (inout Library) throws -> Void) -> Bool {
        var next = library
        do {
            try edit(&next)
        } catch LibraryError.titleMissing {
            problem = String(localized: "Give the book a title first.")
            return false
        } catch LibraryError.freeLimitReached {
            problem = String(localized: "Your 10 free books are used.")
            return false
        } catch {
            problem = String(localized: "That book isn’t here any more.")
            return false
        }
        do {
            try file?.save(next)
        } catch {
            problem = String(localized: "That didn’t save. Your iPhone may be out of space.")
            return false
        }
        library = next
        return true
    }

    /// True when it was done. False when it needs the paid screen first, or could not be saved.
    @discardableResult
    func finish(_ waiting: Waiting) -> Bool {
        if case .style(let style) = waiting { use(style) }
        return change { library in
            switch waiting {
            case .add(let book): try library.add(book, unlimited: unlimited)
            case .start(let book): try library.start(book.id, on: today, unlimited: unlimited)
            case .bring(let plan): library.bring(plan, unlimited: unlimited)
            case .style, .month, .firstResult: break
            }
        }
    }

    /// The reader finished a book they were tracking. Books added as already finished are part of setting up, so they don't count.
    func finishedReading() {
        let count = UserDefaults.standard.integer(forKey: AppModel.finishedKey) + 1
        UserDefaults.standard.set(count, forKey: AppModel.finishedKey)
        gotAResult(rating: [2, 10, 30].contains(count))
    }

    func gotAResult(rating: Bool = false) {
        ratingIsDue = rating
        results += 1
    }

    /// Subscribers never see it, and nobody sees it twice.
    var priceIsNews: Bool { !unlimited && !UserDefaults.standard.bool(forKey: AppModel.priceSeenKey) }
    func sawThePrice() { UserDefaults.standard.set(true, forKey: AppModel.priceSeenKey) }

    func delete(_ book: Book) {
        if change({ try $0.delete(book.id) }), let photo = book.photo { photos.delete(photo) }
    }

    /// Leaves the app as if no book was ever added. Copies the reader saved elsewhere are theirs and stay.
    func deleteEverything() {
        do {
            try file?.erase()
        } catch {
            problem = String(localized: "Your books couldn’t be deleted. Try again.")
            return
        }
        photos.deleteAll()
        Draft.forget()
        library = Library()
        savedBooksAreUnreadable = false
    }

    // MARK: A list from Goodreads

    /// What a Goodreads file would bring in. Nothing is saved yet. Nil when there is nothing to bring, and `problem` says why.
    func goodreads(_ file: Data?) -> (plan: Library.ImportPlan, otherShelves: Int)? {
        guard let file else {
            problem = String(localized: "That file didn’t open.")
            return nil
        }
        do {
            let list = try GoodreadsList(file)
            let plan = library.plan(for: list.books)
            if plan.total > 0 { return (plan, list.otherShelves) }
            problem = String(localized: "Every book in that file is already here.")
        } catch GoodreadsList.Problem.empty {
            problem = String(localized: "That file has no books in it.")
        } catch {
            problem = String(localized: "That isn’t a Goodreads file. Look for goodreads_library_export.csv.")
        }
        return nil
    }

    // MARK: A copy of everything, saved by the reader

    func savedCopy() throws -> Data { try LibraryFile.encode(library, photos: photos.files(library.books.compactMap(\.photo))) }

    /// Adds the books from a saved copy that are not here yet, and never removes any.
    func open(savedCopy data: Data) {
        do {
            let copy = try LibraryFile.open(data)
            if savedBooksAreUnreadable {
                guard bringPhotos(of: copy.library.books, from: copy.photos), change({ $0 = copy.library }) else { return }
                savedBooksAreUnreadable = false
                return
            }
            let plan = library.plan(for: copy.library.books)
            // These books were already the reader's, so they come back even past the free limit.
            if bringPhotos(of: plan.readOrReading + plan.wantToRead, from: copy.photos), change({ $0.bring(plan, unlimited: true) }) {
                problem = plan.total == 0 ? String(localized: "Every book in that copy is already here.") : plan.total == 1 ? String(localized: "1 book is back.") : String(localized: "\(plan.total) books are back.")
            }
        } catch LibraryFile.Problem.tooNew {
            problem = String(localized: "That copy was made by a newer version of the app. Update the app, then try again.")
        } catch {
            problem = String(localized: "That file isn’t a copy of your books.")
        }
    }

    private func bringPhotos(of books: [Book], from files: [String: Data]) -> Bool {
        do {
            for name in books.compactMap(\.photo) {
                if let data = files[name] { try photos.restore(data, as: name) }
            }
            return true
        } catch {
            problem = String(localized: "That didn’t save. Your iPhone may be out of space.")
            return false
        }
    }
}
