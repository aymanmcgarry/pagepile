import Foundation
import Testing
@testable import BookstrataCore
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

/// A tiny list with the same tables that Tools/build_catalog.py makes.
private func tinyCatalog(_ more: String = "") throws -> Catalog {
    let path = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).sqlite").path
    var db: OpaquePointer?
    #expect(sqlite3_open(path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    let sql = """
        CREATE TABLE books(id INTEGER PRIMARY KEY, title TEXT NOT NULL, author TEXT NOT NULL, pages INTEGER, rank INTEGER NOT NULL);
        CREATE VIRTUAL TABLE search USING fts5(title, author, content='', detail=none, columnsize=0, tokenize="unicode61 remove_diacritics 2");
        CREATE TABLE isbns(isbn INTEGER PRIMARY KEY, book INTEGER NOT NULL, pages INTEGER);
        INSERT INTO books VALUES(1,'Pride and Prejudice','Jane Austen',432,1),(2,'Jane Eyre','Charlotte Brontë',532,2),(3,'The Handmaid''s Tale','Margaret Atwood',NULL,3),(4,'Emma''s Year','Ann Lee',90,4),(5,'Emma','Jane Austen',474,5);
        INSERT INTO search(rowid,title,author) SELECT id,replace(title,'''',''),author FROM books;
        INSERT INTO books VALUES(6,'Verity','Colleen Hoover',352,0);
        INSERT INTO search(rowid,title,author) VALUES(6,'Verity Prawda Pride','Colleen Hoover');
        INSERT INTO isbns VALUES(9780306406157,1,480),(9780141439518,1,NULL);
        \(more)
        """
    #expect(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    return try Catalog(path: path)
}

@Test func findsBooksByHalfTypedWordsBestKnownFirst() async throws {
    let catalog = try tinyCatalog()
    #expect(await catalog.search("jan").map(\.id) == [1, 2, 5])
    #expect(await catalog.search("emma").map(\.id) == [5, 4])
    #expect(await catalog.search("austen pri").map(\.id) == [1])
    #expect(await catalog.search("jane eyre").map(\.id) == [2])
    #expect(await catalog.search("handma tal").map(\.id) == [3])
    #expect(await catalog.search("bronte").map(\.id) == [2])
    #expect(await catalog.search("handmaid’s").map(\.id) == [3])
    #expect(await catalog.search("handmaids").map(\.id) == [3])
    #expect(await catalog.search("handmaid's tale").first?.pages == nil)
    #expect(await catalog.search("  \"* ").isEmpty)
}

@Test func aMatchTheReaderCannotSeeComesLast() async throws {
    let catalog = try tinyCatalog()
    #expect(await catalog.search("pri").map(\.id) == [1, 6])
    #expect(await catalog.search("pri", limit: 1).map(\.id) == [1])
    #expect(await catalog.search("prawda").map(\.id) == [6])
}

@Test func findsBooksByBarcode() async throws {
    let catalog = try tinyCatalog()
    #expect(await catalog.book(isbn: "978-0-306-40615-7")?.pages == 480)
    #expect(await catalog.book(isbn: "9780141439518")?.pages == 432)
    #expect(await catalog.book(isbn: "9780000000002") == nil)
}

@Test func aLongAnswerStopsAt25AndHalfTypedWordsStillFindTheBook() async throws {
    let catalog = try tinyCatalog("""
        WITH RECURSIVE n(i) AS (SELECT 100 UNION ALL SELECT i + 1 FROM n WHERE i < 139) INSERT INTO books SELECT i, 'Garden ' || i, 'Ann Lee', 1, i FROM n;
        INSERT INTO search(rowid,title,author) SELECT id,title,author FROM books WHERE id >= 100;
        INSERT INTO books VALUES(200,'Emma Stone','A',NULL,300),(201,'Emmanuel Stone','A',NULL,1),(202,'Other','B',NULL,0),(203,'Violet Hour','B',NULL,9);
        INSERT INTO search(rowid,title,author) VALUES(200,'Emma Stone','A'),(201,'Emmanuel Stone','A'),(202,'Violet Hourglass','B'),(203,'Violet Hour','B');
        """)
    #expect(await catalog.search("garden").map(\.id) == Array(100..<125))
    #expect(await catalog.search("garden", limit: 3).map(\.id) == [100, 101, 102])
    #expect(await catalog.search("garden 100").first?.pages == 1)
    // A whole first word is meant as it stands, so Emmanuel stays away.
    #expect(await catalog.search("emma sto").map(\.id) == [200])
    #expect(await catalog.search("viol hou", limit: 1).map(\.id) == [203])
}
