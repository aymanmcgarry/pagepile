import Foundation

/// Reads the CSV file that Goodreads lets people download.
public struct GoodreadsList: Sendable {
    public let books: [Book]
    /// Books on shelves the reader made up, such as "did not finish". They are left out.
    public let otherShelves: Int

    public enum Problem: Error, Equatable {
        case notAGoodreadsFile
        case empty
    }

    public init(_ data: Data, now: Date = Date()) throws {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw Problem.notAGoodreadsFile
        }
        var rows = CSV.rows(text)
        guard let header = rows.first else { throw Problem.notAGoodreadsFile }
        rows.removeFirst()
        let columns = Dictionary(header.enumerated().map { ($1.trimmingCharacters(in: .whitespacesAndNewlines), $0) }, uniquingKeysWith: { a, _ in a })
        guard columns["Title"] != nil, columns["Exclusive Shelf"] != nil else { throw Problem.notAGoodreadsFile }

        var books: [Book] = []
        var other = 0
        for row in rows {
            func field(_ name: String) -> String {
                guard let index = columns[name], index < row.count else { return "" }
                return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let title = GoodreadsList.withoutSeries(field("Title"))
            guard !title.isEmpty else { continue }
            let shelf: Shelf
            switch field("Exclusive Shelf") {
            case "read": shelf = .finished
            case "currently-reading": shelf = .reading
            case "to-read": shelf = .wantToRead
            default: other += 1; continue
            }
            let added = Day(field("Date Added"))
            books.append(Book(
                title: title, author: field("Author").split(separator: " ").joined(separator: " "),
                pages: Int(field("Number of Pages")), isbn: ISBN.normalize(field("ISBN13")) ?? ISBN.normalize(field("ISBN")),
                shelf: shelf, started: shelf == .reading ? added : nil,
                finishes: shelf == .finished ? [Finish(day: Day(field("Date Read")), stars: Int(field("My Rating")))] : [],
                added: added?.date() ?? now, note: field("Private Notes")
            ))
        }
        guard !books.isEmpty else { throw Problem.empty }
        self.books = books
        otherShelves = other
    }

    /// "The Way of Kings (The Stormlight Archive, #1)" becomes "The Way of Kings".
    static func withoutSeries(_ title: String) -> String {
        guard title.hasSuffix(")"), let open = title.lastIndex(of: "("), title[open...].contains("#") else { return title }
        let short = title[..<open].trimmingCharacters(in: .whitespaces)
        return short.isEmpty ? title : short
    }
}

enum CSV {
    /// Handles quotes, doubled quotes, and line breaks inside quotes.
    static func rows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = String.UnicodeScalarView()
        var quoted = false
        let scalars = Array((text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text).unicodeScalars)
        var index = 0
        func endField() { row.append(String(field)); field = String.UnicodeScalarView() }
        func endRow() {
            endField()
            if row != [""] { rows.append(row) }
            row = []
        }
        while index < scalars.count {
            let scalar = scalars[index]
            if quoted {
                if scalar == "\"" {
                    if index + 1 < scalars.count, scalars[index + 1] == "\"" { field.append("\""); index += 1 } else { quoted = false }
                } else {
                    field.append(scalar)
                }
            } else {
                switch scalar {
                case "\"": quoted = true
                case ",": endField()
                case "\r": if index + 1 >= scalars.count || scalars[index + 1] != "\n" { endRow() }
                case "\n": endRow()
                default: field.append(scalar)
                }
            }
            index += 1
        }
        if !field.isEmpty || !row.isEmpty { endRow() }
        return rows
    }
}
