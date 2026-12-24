import Foundation
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

/// The list of well-known books that ships inside the app, so search works with no internet.
public actor Catalog {
    public struct Entry: Hashable, Sendable, Identifiable {
        public let id: Int
        public let title: String
        public let author: String
        public let pages: Int?

        public func book(on shelf: Shelf, isbn: String? = nil) -> Book {
            Book(title: title, author: author, pages: pages, isbn: isbn, shelf: shelf)
        }
    }

    public enum Problem: Error { case cannotOpen }

    // Only the actor touches it after init, and deinit runs when nobody else can.
    private nonisolated(unsafe) let database: OpaquePointer

    public init(path: String) throws {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(path, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw Problem.cannotOpen
        }
        database = handle
    }

    deinit { sqlite3_close(database) }

    /// Best-known books first. The last word may be half typed.
    public func search(_ text: String, limit: Int = 25) -> [Entry] {
        let words = Catalog.words(text)
        guard !words.isEmpty else { return [] }
        let match = words.map { "\"\($0)\"*" }.joined(separator: " ")
        return rows(
            "SELECT b.id, b.title, b.author, b.pages FROM search s JOIN books b ON b.id = s.rowid WHERE search MATCH ?1 ORDER BY b.rank LIMIT ?2",
            { sqlite3_bind_text($0, 1, match, -1, Catalog.copy); sqlite3_bind_int64($0, 2, Int64(limit)) }
        )
    }

    public func book(isbn: String) -> Entry? {
        guard let normal = ISBN.normalize(isbn), let number = Int64(normal) else { return nil }
        return rows(
            "SELECT b.id, b.title, b.author, COALESCE(i.pages, b.pages) FROM isbns i JOIN books b ON b.id = i.book WHERE i.isbn = ?1",
            { sqlite3_bind_int64($0, 1, number) }
        ).first
    }

    /// The list is indexed without apostrophes, so "handmaids" and "handmaid’s" both find the book.
    static func words(_ text: String) -> [String] {
        text.filter { !"'’‘".contains($0) }
            .split { !($0.isLetter || $0.isNumber) }.map(String.init)
    }

    private static let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private func rows(_ sql: String, _ bind: (OpaquePointer) -> Void) -> [Entry] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK, let statement else { return [] }
        defer { sqlite3_finalize(statement) }
        bind(statement)
        var found: [Entry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            func text(_ column: Int32) -> String { sqlite3_column_text(statement, column).map { String(cString: $0) } ?? "" }
            let pages = Int(sqlite3_column_int64(statement, 3))
            found.append(Entry(id: Int(sqlite3_column_int64(statement, 0)), title: text(1), author: text(2), pages: pages > 0 ? pages : nil))
        }
        return found
    }
}
