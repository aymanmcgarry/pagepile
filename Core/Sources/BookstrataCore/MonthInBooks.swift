import Foundation

/// The page made from one month of the reader's own finished books.
public struct MonthInBooks: Equatable, Sendable {
    /// In the order they were finished.
    public let bands: [Library.Band]
    /// The 1st of the month.
    public let month: Day
    /// Books finished the month before.
    public let countBefore: Int

    public init(_ month: Day, in library: Library) {
        self.month = month.firstOfMonth
        let before = month.firstOfMonth.addingMonths(-1)
        var bands: [Library.Band] = []
        var countBefore = 0
        for band in library.stack.reversed() {
            guard let day = band.finish.day?.firstOfMonth else { continue }
            if day == self.month { bands.append(band) } else if day == before { countBefore += 1 }
        }
        self.bands = bands
        self.countBefore = countBefore
    }

    public var count: Int { bands.count }
    public var pages: Int { bands.reduce(0) { $0 + ($1.book.pages ?? 0) } }

    /// Up to three covers are drawn big, and three of them have to fit on a page 312 wide. Nil when there are more.
    public var bigCoverWidth: Double? { count > 3 ? nil : count == 3 ? 98 : 116 }

    /// Nil when nothing was rated.
    public var averageStars: Double? {
        let stars = bands.compactMap(\.finish.stars)
        return stars.isEmpty ? nil : Double(stars.reduce(0, +)) / Double(stars.count)
    }

    /// The highest rated, and the later one when two are level.
    public var lovedMost: Book? {
        bands.filter { $0.finish.stars != nil }.reduce(nil as Library.Band?) { best, band in
            (band.finish.stars ?? 0) >= (best?.finish.stars ?? 0) ? band : best
        }?.book
    }

    public var longest: Book? { bands.map(\.book).filter { $0.pages != nil }.max { ($0.pages ?? 0) < ($1.pages ?? 0) } }

    /// Counts the first and the last day. Only the newest reading of a book has a start date.
    public var fastest: (book: Book, days: Int)? {
        bands.compactMap { band -> (book: Book, days: Int)? in
            guard let started = band.book.started, let day = band.finish.day, band.book.shelf == .finished,
                  band.finish == band.book.latestFinish, started <= day else { return nil }
            return (band.book, started.days(until: day) + 1)
        }
        .min { $0.days < $1.days }
    }

    /// The 1st of every month with a finished book, newest first.
    public static func months(in library: Library) -> [Day] {
        Set(library.stack.compactMap { $0.finish.day?.firstOfMonth }).sorted(by: >)
    }
}
