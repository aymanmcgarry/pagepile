import Foundation

/// How far a reader is, and where that is in a copy of another length, on an e-reader or in a recording.
public struct Place: Equatable, Sendable {
    public let page: Int
    public let pages: Int

    /// Nil without a page count, because then nothing can be compared.
    public init?(page: Int, pages: Int?) {
        guard let pages, pages > 0 else { return nil }
        self.pages = pages
        self.page = min(max(0, page), pages)
    }

    /// The spot in something `length` long. Only the very end is the end, and a book that was opened is never back at zero.
    private func spot(in length: Int) -> Int {
        guard page > 0, length > 1 else { return page == pages ? max(0, length) : 0 }
        guard page < pages else { return length }
        return min(length - 1, max(1, Int((Double(page) / Double(pages) * Double(length)).rounded())))
    }

    public func page(inCopyOf otherPages: Int) -> Int { spot(in: otherPages) }
    public var percent: Int { spot(in: 100) }
    public func minutes(inRecordingOf length: Int) -> Int { spot(in: length) }

    /// The page in this copy for a spot in something `length` long: 43 of 100 percent, or minute 200 of 695.
    public static func page(at spot: Int, of length: Int, pages: Int) -> Int? {
        Place(page: spot, pages: length)?.page(inCopyOf: pages)
    }
}
