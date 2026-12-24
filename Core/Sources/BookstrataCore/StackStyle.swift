import Foundation

/// The ways a stack can be drawn. Color bands are free. Each month's app update adds one for subscribers, at the end of the list.
public enum StackStyle: String, CaseIterable, Sendable {
    case bands, loosePile, bookshelf

    /// The styles that come with the plan, oldest first.
    public static let monthly = allCases.filter { $0 != .bands }
    public static let newest = monthly.last!

    /// What to draw. The reader's choice comes back by itself if they subscribe again.
    public static func shown(chosen: StackStyle, unlimited: Bool) -> StackStyle { unlimited ? chosen : .bands }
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
