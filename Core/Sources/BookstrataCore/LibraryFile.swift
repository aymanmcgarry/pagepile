import Foundation

/// Keeps the library in one file on the phone, which the iPhone's own backup includes.
public struct LibraryFile: Sendable {
    private struct Saved: Codable {
        var version = 1
        var library: Library
        /// The reader's cover photos by file name. Only in the copy a reader saves; on the phone they are files of their own.
        var photos: [String: Data]?
    }

    public enum Problem: Error, Equatable {
        /// The file is not one of ours, or is damaged.
        case unreadable
        /// Saved by a newer version of the app.
        case tooNew
    }

    public let url: URL
    private var previous: URL { url.appendingPathExtension("previous") }

    public init(url: URL) { self.url = url }

    /// A new library when nothing was saved yet. Falls back to the copy before the last save when the file is damaged.
    public func load() throws -> Library {
        let files = FileManager.default
        guard files.fileExists(atPath: url.path) || files.fileExists(atPath: previous.path) else { return Library() }
        do {
            return try LibraryFile.decode(Data(contentsOf: url))
        } catch Problem.tooNew {
            throw Problem.tooNew
        } catch {
            guard let data = try? Data(contentsOf: previous) else { throw Problem.unreadable }
            return try LibraryFile.decode(data)
        }
    }

    public func save(_ library: Library) throws {
        let files = FileManager.default
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Only a file that still reads correctly may replace the fallback copy.
        if let current = try? Data(contentsOf: url), (try? LibraryFile.decode(current)) != nil {
            try current.write(to: previous, options: .atomic)
        }
        try LibraryFile.encode(library).write(to: url, options: .atomic)
    }

    /// Removes every trace of the library, the fallback copy too.
    public func erase() throws {
        // The fallback goes first. If only it goes, the library is still whole.
        for file in [previous, url] where FileManager.default.fileExists(atPath: file.path) {
            try FileManager.default.removeItem(at: file)
        }
    }

    /// The same format is used for the copy a reader saves from Settings.
    public static func encode(_ library: Library, photos: [String: Data]? = nil) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(Saved(library: library, photos: photos))
    }

    public static func decode(_ data: Data) throws -> Library { try open(data).library }

    /// Everything in a copy the reader saved.
    public static func open(_ data: Data) throws -> (library: Library, photos: [String: Data]) {
        struct Version: Codable { var version: Int }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let version = try? decoder.decode(Version.self, from: data).version else { throw Problem.unreadable }
        guard version <= 1 else { throw Problem.tooNew }
        guard let saved = try? decoder.decode(Saved.self, from: data) else { throw Problem.unreadable }
        return (saved.library, saved.photos ?? [:])
    }
}
