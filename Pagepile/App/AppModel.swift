import Foundation
import Observation
import PagepileCore

/// What the reader was doing when the free books ran out. It is finished for them after they pay.
enum Waiting: Identifiable {
    case add(Book)
    case start(Book)
    case bring(Library.ImportPlan)

    var id: String {
        switch self {
        case .add(let book), .start(let book): book.id.uuidString
        case .bring: "bring"
        }
    }

    var book: Book? {
        switch self {
        case .add(let book), .start(let book): book
        case .bring: nil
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

    init(library: Library, file: LibraryFile?, unreadable: Bool = false, store: Store, photos: PhotoFolder, catalog: Catalog?) {
        self.library = library
        self.file = file
        self.savedBooksAreUnreadable = unreadable
        self.store = store
        self.photos = photos
        self.catalog = catalog
    }

    static func launch() -> AppModel {
        let folder = URL.applicationSupportDirectory.appending(path: "Pagepile", directoryHint: .isDirectory)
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
        }
        #endif
        let file = LibraryFile(url: folder.appending(path: "library.json"))
        let store = Store()
        store.listen()
        do {
            return AppModel(library: try file.load(), file: file, store: store, photos: photos, catalog: catalog)
        } catch {
            return AppModel(library: Library(), file: file, unreadable: true, store: store, photos: photos, catalog: catalog)
        }
    }

    var today: Day { Day(Date()) }
    var unlimited: Bool { store.unlimited }
    var hasRoom: Bool { library.hasRoom(unlimited: unlimited) }

    /// "3 of 10 free books used", or nil once unlimited.
    var freeCount: String? {
        unlimited ? nil : "\(min(library.freeBooksUsed, Library.freeBooks)) of \(Library.freeBooks) free books used"
    }

    /// Makes a change and saves it. The change is undone when it cannot be saved.
    /// Returns false when nothing changed.
    @discardableResult
    func change(_ edit: (inout Library) throws -> Void) -> Bool {
        var next = library
        do {
            try edit(&next)
        } catch LibraryError.titleMissing {
            problem = "Give the book a title first."
            return false
        } catch LibraryError.freeLimitReached {
            problem = "Your 10 free books are used."
            return false
        } catch {
            problem = "That book isn’t here any more."
            return false
        }
        do {
            try file?.save(next)
        } catch {
            problem = "That didn’t save. Your iPhone may be out of space."
            return false
        }
        library = next
        return true
    }

    /// True when it was done. False when it needs the paid screen first, or could not be saved.
    @discardableResult
    func finish(_ waiting: Waiting) -> Bool {
        change { library in
            switch waiting {
            case .add(let book): try library.add(book, unlimited: unlimited)
            case .start(let book): try library.start(book.id, on: today, unlimited: unlimited)
            case .bring(let plan): library.bring(plan, unlimited: unlimited)
            }
        }
    }

    func delete(_ book: Book) {
        if change({ try $0.delete(book.id) }), let photo = book.photo { photos.delete(photo) }
    }

    // MARK: A copy of everything, saved by the reader

    func savedCopy() throws -> Data { try LibraryFile.encode(library) }

    /// Adds the books from a saved copy that are not here yet, and never removes any.
    func open(savedCopy data: Data) {
        do {
            let copy = try LibraryFile.decode(data)
            if savedBooksAreUnreadable {
                try file?.save(copy)
                library = copy
                savedBooksAreUnreadable = false
                return
            }
            let plan = library.plan(for: copy.books)
            // These books were already the reader's, so they come back even past the free limit.
            if change({ $0.bring(plan, unlimited: true) }) {
                problem = plan.total == 0 ? "Every book in that copy is already here." : "\(plan.total) books are back."
            }
        } catch LibraryFile.Problem.tooNew {
            problem = "That copy was made by a newer version of the app. Update the app, then try again."
        } catch {
            problem = "That file isn’t a copy of your books."
        }
    }
}
