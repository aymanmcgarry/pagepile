import BookstrataCore
import Foundation

extension String {
    init(localized: String) { self = localized }
}

@MainActor final class Store {
    var unlimited: Bool
    init(unlimited: Bool = false) { self.unlimited = unlimited }
    private(set) var isListening = false
    func listen() { isListening = true }
}

/// Keeps the photos in memory. It says no when `isFull`.
@MainActor final class PhotoFolder {
    var kept: [String: Data] = [:]
    var isFull = false
    init(folder: URL) {}
    func delete(_ name: String) { kept[name] = nil }
    func deleteAll() { kept = [:] }
    func files(_ names: [String]) -> [String: Data] { kept.filter { names.contains($0.key) } }
    func restore(_ data: Data, as name: String) throws {
        if isFull { throw CocoaError(.fileWriteOutOfSpace) }
        kept[name] = data
    }
}

@MainActor struct Demo {
    static let requested: Demo? = nil
    static let today: Day? = Day("2026-12-20")
    let unlimited = false, library = Library()
}

#if os(Linux)
extension URL {
    static var applicationSupportDirectory: URL { FileManager.default.temporaryDirectory }
}
#endif
