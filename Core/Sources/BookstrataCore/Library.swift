import Foundation

public enum LibraryError: Error, Equatable {
    /// The free books are used up. Nothing was changed.
    case freeLimitReached
    case unknownBook
    case titleMissing
}

/// Everything the reader has saved, and the rules for changing it.
public struct Library: Codable, Equatable, Sendable {
    public static let freeBooks = 10
    public static let defaultGoal = 12

    public private(set) var books: [Book]
    public var goal: Int {
        didSet { goal = min(999, max(1, goal)) }
    }

    public init(books: [Book] = [], goal: Int = Library.defaultGoal) {
        self.books = books
        self.goal = min(999, max(1, goal))
    }

    // MARK: The free limit

    /// Books being read or finished. Want to read never counts, and reading a book again does not count twice.
    public var freeBooksUsed: Int { books.count { $0.shelf != .wantToRead } }

    public func hasRoom(unlimited: Bool) -> Bool { unlimited || freeBooksUsed < Library.freeBooks }

    // MARK: Lists

    /// Most recently started first.
    public var reading: [Book] {
        books.filter { $0.shelf == .reading }
            .sorted { ($0.started ?? Day($0.added), $0.added) > ($1.started ?? Day($1.added), $1.added) }
    }

    /// Newest first.
    public var wantToRead: [Book] {
        books.filter { $0.shelf == .wantToRead }.sorted { $0.added > $1.added }
    }

    /// One band for each time a book was finished, newest on top. Undated ones sit at the bottom.
    public struct Band: Identifiable, Hashable, Sendable {
        public let book: Book
        public let finish: Finish
        let turn: Int
        public var id: String { "\(book.id)-\(turn)" }
    }

    public var stack: [Band] {
        books.flatMap { book in book.finishes.enumerated().map { Band(book: book, finish: $1, turn: $0) } }
            .sorted {
                switch ($0.finish.day, $1.finish.day) {
                case let (a?, b?) where a != b: a > b
                case (_?, nil): true
                case (nil, _?): false
                default: ($0.book.added, $0.id) > ($1.book.added, $1.id)
                }
            }
    }

    public func book(_ id: Book.ID) -> Book? { books.first { $0.id == id } }

    /// Matches anywhere in the title or author, ignoring case and accents.
    public func search(_ text: String) -> [Book] {
        let words = text.split(separator: " ").map { Book.key(String($0)) }.filter { !$0.isEmpty }
        guard !words.isEmpty else { return [] }
        return books.filter { book in
            let whole = Book.key(book.title) + " " + Book.key(book.author)
            return words.allSatisfy(whole.contains)
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// The saved copy of a book the reader is about to add again.
    public func existing(like book: Book) -> Book? { books.first { $0.isSameBook(as: book) } }

    // MARK: Changes

    public mutating func add(_ book: Book, unlimited: Bool) throws {
        guard !book.title.isEmpty else { throw LibraryError.titleMissing }
        // A double tap must not add it twice.
        guard self.book(book.id) == nil else { return }
        guard book.shelf == .wantToRead || hasRoom(unlimited: unlimited) else { throw LibraryError.freeLimitReached }
        books.append(book)
    }

    /// Moves a book from the want-to-read list to reading.
    public mutating func start(_ id: Book.ID, on day: Day, unlimited: Bool) throws {
        let index = try position(of: id)
        guard books[index].shelf == .wantToRead else { return }
        guard hasRoom(unlimited: unlimited) else { throw LibraryError.freeLimitReached }
        books[index].shelf = .reading
        books[index].started = day
        books[index].page = 0
    }

    public mutating func setPage(_ page: Int, for id: Book.ID) throws {
        let index = try position(of: id)
        books[index].page = min(max(0, page), books[index].pages ?? 99_999)
    }

    /// Finishing never needs payment: the book already has its place.
    public mutating func finish(_ id: Book.ID, on day: Day, stars: Int?) throws {
        let index = try position(of: id)
        guard books[index].shelf == .reading else { return }
        books[index].shelf = .finished
        books[index].page = books[index].pages ?? books[index].page
        books[index].finishes.append(Finish(day: day, stars: stars))
        books[index].sortFinishes()
    }

    /// Goes back to page 0 and keeps the earlier finish. Never needs payment.
    public mutating func readAgain(_ id: Book.ID, on day: Day) throws {
        let index = try position(of: id)
        guard books[index].shelf == .finished else { return }
        books[index].shelf = .reading
        books[index].started = day
        books[index].page = 0
    }

    /// Saves changes to the details. The shelf only changes through `start`, `finish` and `readAgain`.
    public mutating func update(_ book: Book) throws {
        let index = try position(of: book.id)
        guard !book.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw LibraryError.titleMissing }
        var changed = book
        changed.shelf = books[index].shelf
        if let pages = changed.pages { changed.page = min(changed.page, pages) }
        changed.sortFinishes()
        books[index] = changed
    }

    /// Always allowed, and frees a place.
    @discardableResult
    public mutating func delete(_ id: Book.ID) throws -> Book {
        books.remove(at: try position(of: id))
    }

    // MARK: Bringing books in

    public struct ImportPlan: Equatable, Sendable {
        /// Books not already saved, newest first.
        public let readOrReading: [Book]
        public let wantToRead: [Book]
        public let alreadySaved: Int
        /// How many of `readOrReading` fit in the free places that are left.
        public let freeCount: Int

        public var total: Int { readOrReading.count + wantToRead.count }
        public var fitsFree: Bool { readOrReading.count <= freeCount }
    }

    public func plan(for incoming: [Book]) -> ImportPlan {
        var seen = Set(books.flatMap(\.sameBookKeys))
        var fresh: [Book] = []
        for book in incoming where !book.title.isEmpty {
            let keys = book.sameBookKeys
            if seen.isDisjoint(with: keys) { fresh.append(book) }
            seen.formUnion(keys)
        }
        let read = fresh.filter { $0.shelf != .wantToRead }.sorted { $0.importOrder > $1.importOrder }
        return ImportPlan(
            readOrReading: read, wantToRead: fresh.filter { $0.shelf == .wantToRead },
            alreadySaved: incoming.count - fresh.count, freeCount: max(0, Library.freeBooks - freeBooksUsed)
        )
    }

    /// Brings everything when unlimited, or the newest that fit plus the whole want-to-read list.
    public mutating func bring(_ plan: ImportPlan, unlimited: Bool) {
        let room = unlimited ? plan.readOrReading.count : max(0, Library.freeBooks - freeBooksUsed)
        books += plan.readOrReading.prefix(room) + plan.wantToRead
    }

    private func position(of id: Book.ID) throws -> Int {
        guard let index = books.firstIndex(where: { $0.id == id }) else { throw LibraryError.unknownBook }
        return index
    }
}

extension Book {
    mutating func sortFinishes() {
        // Undated finishes came from an imported list, so they are the oldest.
        finishes = finishes.enumerated().sorted {
            switch ($0.element.day, $1.element.day) {
            case let (a?, b?) where a != b: a < b
            case (nil, _?): true
            case (_?, nil): false
            default: $0.offset < $1.offset
            }
        }.map(\.element)
    }

    fileprivate var sameBookKeys: Set<String> {
        var keys: Set = ["t:" + Book.key(title) + "|" + Book.key(author)]
        if let isbn { keys.insert("i:" + isbn) }
        return keys
    }

    /// Books being read come first, then the most recently finished.
    fileprivate var importOrder: (Int, Day, Date) {
        let oldest = Day(year: 1, month: 1, day: 1)!
        return (shelf == .reading ? 1 : 0, latestFinish?.day ?? oldest, added)
    }
}
