import Foundation

public enum Shelf: String, Codable, Sendable, CaseIterable {
    case wantToRead, reading, finished
}

/// One time a book was finished. A book read twice has two.
public struct Finish: Codable, Hashable, Sendable {
    /// Nil when an imported list did not say when.
    public var day: Day?
    /// 1 to 5, or nil when the reader gave none.
    public var stars: Int?

    public init(day: Day?, stars: Int? = nil) {
        self.day = day
        self.stars = stars.flatMap { (1...5).contains($0) ? $0 : nil }
    }
}

public struct Book: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var author: String
    public var pages: Int?
    /// 13 digits, or nil.
    public var isbn: String?
    public var shelf: Shelf
    /// The page the reader is on. Only means something while reading.
    public var page: Int
    public var started: Day?
    /// Oldest first.
    public var finishes: [Finish]
    public var added: Date
    /// Which of the app's cover designs to draw.
    public var cover: Int
    /// The file name of the reader's own photo of the cover.
    public var photo: String?
    /// The reader's own words, or nil. Never empty.
    public var note: String?
    /// How long the reader's other copies are: another paper copy in pages, the audiobook in minutes.
    public var otherPages: Int?
    public var otherMinutes: Int?

    public init(
        id: UUID = UUID(), title: String, author: String = "", pages: Int? = nil, isbn: String? = nil,
        shelf: Shelf, page: Int = 0, started: Day? = nil, finishes: [Finish] = [], added: Date = Date(),
        cover: Int? = nil, photo: String? = nil, note: String? = nil, otherPages: Int? = nil, otherMinutes: Int? = nil
    ) {
        self.id = id
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.author = author.trimmingCharacters(in: .whitespacesAndNewlines)
        self.pages = pages.flatMap { $0 > 0 ? $0 : nil }
        self.isbn = isbn.flatMap(ISBN.normalize)
        self.shelf = shelf
        self.page = page
        self.started = started
        self.finishes = finishes
        self.added = added
        self.cover = cover ?? CoverDesign.pick(title: title, author: author)
        self.photo = photo
        self.note = Book.kept(note)
        self.otherPages = otherPages
        self.otherMinutes = otherMinutes
    }

    /// A note with nothing in it is no note.
    public static func kept(_ note: String?) -> String? {
        guard let text = note?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }

    /// 0 to 1, or nil when the book has no page count.
    public var progress: Double? {
        guard let pages, pages > 0 else { return nil }
        return min(1, max(0, Double(page) / Double(pages)))
    }

    public var latestFinish: Finish? { finishes.last }

    /// Two entries for the same book, whichever list they came from.
    func isSameBook(as other: Book) -> Bool {
        if let isbn, isbn == other.isbn { return true }
        return Book.key(title) == Book.key(other.title) && Book.key(author) == Book.key(other.author)
    }

    static func key(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
            .reduce(into: "") { $0.unicodeScalars.append($1) }
    }
}

public enum ISBN {
    /// Turns a 10 or 13 digit ISBN, with or without dashes, into 13 digits. Nil when the check digit is wrong.
    public static func normalize(_ text: String) -> String? {
        let kept = text.uppercased().filter { ($0.isASCII && $0.isNumber) || $0 == "X" }
        if kept.count == 13, !kept.contains("X") {
            guard kept.hasPrefix("978") || kept.hasPrefix("979") else { return nil }
            return checkDigit(String(kept.prefix(12))) == kept.last ? kept : nil
        }
        guard kept.count == 10, !kept.dropLast().contains("X") else { return nil }
        let sum = kept.enumerated().reduce(0) { $0 + (10 - $1.offset) * ($1.element == "X" ? 10 : $1.element.wholeNumberValue ?? 0) }
        guard sum % 11 == 0 else { return nil }
        let body = "978" + kept.prefix(9)
        return checkDigit(body).map { body + String($0) }
    }

    private static func checkDigit(_ twelve: String) -> Character? {
        let sum = twelve.enumerated().reduce(0) { $0 + ($1.element.wholeNumberValue ?? 0) * ($1.offset.isMultiple(of: 2) ? 1 : 3) }
        return String((10 - sum % 10) % 10).first
    }
}

/// How the app picks a cover for a book. The colors themselves live with the screens.
public enum CoverDesign {
    public static let count = 14

    /// The same book always gets the same cover, on every phone.
    public static func pick(title: String, author: String) -> Int {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in (Book.key(title) + "|" + Book.key(author)).utf8 {
            hash = (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
        // Close titles only differ in the low bits, so mix in the high ones before choosing.
        hash = (hash ^ (hash >> 33)) &* 0xff51_afd7_ed55_8ccd
        return Int((hash >> 33) % UInt64(count))
    }
}
