import Foundation

/// The numbers and bars on the Year screen.
public struct YearInBooks: Equatable, Sendable {
    public let year: Int
    public let goal: Int
    /// January to December, each in the order the books were finished.
    public let months: [[Library.Band]]

    public init(_ year: Int, in library: Library) {
        self.year = year
        goal = library.goal
        var months = Array(repeating: [Library.Band](), count: 12)
        for band in library.stack.reversed() {
            guard let day = band.finish.day, day.year == year else { continue }
            months[day.month - 1].append(band)
        }
        self.months = months
    }

    /// Newest on top, for the picture to share.
    public var bands: [Library.Band] { months.flatMap { $0 }.reversed() }
    public var count: Int { months.reduce(0) { $0 + $1.count } }
    public var pages: Int { bands.reduce(0) { $0 + ($1.book.pages ?? 0) } }

    /// Only counts books with a page count, so a missing one does not drag the average down.
    public var pagesPerBook: Int? {
        let counted = bands.compactMap(\.book.pages)
        guard !counted.isEmpty else { return nil }
        return Int((Double(counted.reduce(0, +)) / Double(counted.count)).rounded())
    }

    public var goalProgress: Double { min(1, Double(count) / Double(goal)) }

    /// Every year with a finished book, newest first, always including this one.
    public static func years(in library: Library, current: Int) -> [Int] {
        Set(library.stack.compactMap(\.finish.day?.year) + [current]).sorted(by: >)
    }
}
