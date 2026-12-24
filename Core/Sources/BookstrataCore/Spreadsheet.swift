import Foundation

extension Library {
    /// One row for each book, for a spreadsheet or another reading app. It has the column names those apps already read.
    /// A book read more than once shows its latest date and how many times it was read.
    public func spreadsheet() -> Data {
        var rows = [["Title", "Author", "ISBN13", "Number of Pages", "Exclusive Shelf", "Date Read", "My Rating", "Read Count", "Date Added", "Page", "Private Notes"]]
        for book in books {
            let shelf = switch book.shelf {
            case .finished: "read"
            case .reading: "currently-reading"
            case .wantToRead: "to-read"
            }
            rows.append([
                // The = keeps a spreadsheet from turning the long number into 9.78E+12.
                book.title, book.author, book.isbn.map { "=\"\($0)\"" } ?? "", book.pages.map(String.init) ?? "", shelf,
                book.latestFinish?.day.map(Library.slashed) ?? "", String(book.latestFinish?.stars ?? 0), String(book.finishes.count),
                Library.slashed(Day(book.added)), book.shelf == .reading ? String(book.page) : "", book.note ?? "",
            ])
        }
        // The mark at the start tells spreadsheets that accents are UTF-8.
        return Data(("\u{FEFF}" + rows.map { $0.map(Library.quoted).joined(separator: ",") + "\r\n" }.joined()).utf8)
    }

    private static func slashed(_ day: Day) -> String { day.description.replacingOccurrences(of: "-", with: "/") }

    private static func quoted(_ text: String) -> String {
        guard text.contains(where: { "\",\n\r".contains($0) || $0 == "\r\n" }) else { return text }
        return "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
