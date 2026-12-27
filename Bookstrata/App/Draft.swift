import BookstrataCore
import Foundation

/// What the reader is typing, before it becomes a book.
struct Draft: Codable, Equatable {
    var title = ""
    var author = ""
    var pages = ""
    /// Nil lets the app choose from the title.
    var cover: Int?
    var photo: String?

    var isComplete: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(title: String) { self.title = title }

    init(_ book: Book) {
        title = book.title
        author = book.author
        pages = book.pages.map { $0.formatted(.number.grouping(.never)) } ?? ""
        cover = book.cover
        photo = book.photo
    }

    // A new book that is only half typed is kept until it is added or left on purpose.
    private static let key = "halfTypedBook"
    static var kept: Draft? { UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Draft.self, from: $0) } }
    static func forget() { UserDefaults.standard.removeObject(forKey: key) }
    func keep() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: Draft.key) }

    func book(isbn: String? = nil) -> Book {
        Book(title: title, author: author, pages: Int(typed: pages), isbn: isbn, shelf: .wantToRead, cover: cover, photo: photo)
    }
}
