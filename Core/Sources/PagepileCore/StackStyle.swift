import Foundation

/// The ways a stack can be drawn. Color bands are free. A new one opens on the 1st of every month for subscribers.
public enum StackStyle: String, CaseIterable, Sendable {
    case bands, loosePile, bookshelf, pageEdges, coverWall, bigType, midnight

    /// The month the first monthly style belongs to. Set it to the release month before sending a version to Apple.
    public static let firstMonth = Day(year: 2027, month: 1, day: 1)!
    /// Every monthly style in this version, in the order they open.
    public static let monthly = allCases.filter { $0 != .bands }

    public enum Status: Equatable, Sendable {
        case free
        /// Opened this month.
        case new
        case open(since: Day)
        case coming(Day)
    }

    /// The day it opens. Nil for the free one.
    public var opens: Day? {
        StackStyle.monthly.firstIndex(of: self).map { StackStyle.firstMonth.addingMonths($0) }
    }

    public func status(on today: Day) -> Status {
        guard let opens else { return .free }
        if opens.year == today.year, opens.month == today.month { return .new }
        if opens < today { return .open(since: opens) }
        // Someone who subscribes before the first month still gets the first style.
        return self == StackStyle.monthly.first ? .new : .coming(opens)
    }

    public func isOpen(on today: Day) -> Bool {
        if case .coming = status(on: today) { false } else { true }
    }

    /// The monthly style that opened last.
    public static func newest(on today: Day) -> StackStyle {
        monthly.last { $0.isOpen(on: today) } ?? .loosePile
    }

    /// Newest first, with the free one last.
    public static func open(on today: Day) -> [StackStyle] { monthly.filter { $0.isOpen(on: today) }.reversed() + [.bands] }
    /// Soonest first.
    public static func coming(on today: Day) -> [StackStyle] { monthly.filter { !$0.isOpen(on: today) } }

    /// What to draw. The reader's choice comes back by itself if they subscribe again.
    public static func shown(chosen: StackStyle, unlimited: Bool, on today: Day) -> StackStyle {
        unlimited && chosen.isOpen(on: today) ? chosen : .bands
    }
}

/// Puts upright books on shelves, filling each one before starting the next.
public func shelves(widths: [Double], room: Double, gap: Double) -> [Range<Int>] {
    var shelves: [Range<Int>] = []
    var start = 0
    var used = 0.0
    for (index, width) in widths.enumerated() {
        if index > start, used + gap + width > room {
            shelves.append(start..<index)
            start = index
            used = 0
        }
        used += (index > start ? gap : 0) + width
    }
    if start < widths.count { shelves.append(start..<widths.count) }
    return shelves
}
