import UIKit

/// The reader's own cover photos, kept as small files next to the library.
@MainActor
final class PhotoFolder {
    private let folder: URL
    private let cache = NSCache<NSString, UIImage>()

    init(folder: URL) { self.folder = folder }

    /// Nil for a name this app never made, so a file from elsewhere can't point outside the folder.
    private func place(_ name: String) -> URL? {
        guard name.hasSuffix(".jpg"), UUID(uuidString: String(name.dropLast(4))) != nil else { return nil }
        return folder.appending(path: name)
    }

    /// Shrinks the photo to the size a cover is ever shown at, and returns its file name.
    func save(_ image: UIImage) throws -> String {
        let scale = min(1, 900 / max(image.size.width, image.size.height, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let data = small.jpegData(compressionQuality: 0.82) else { throw CocoaError(.fileWriteUnknown) }
        let name = UUID().uuidString + ".jpg"
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: folder.appending(path: name), options: .atomic)
        cache.setObject(small, forKey: name as NSString)
        return name
    }

    func image(_ name: String) -> UIImage? {
        if let image = cache.object(forKey: name as NSString) { return image }
        guard let file = place(name), let image = UIImage(contentsOfFile: file.path(percentEncoded: false)) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }

    func delete(_ name: String) {
        cache.removeObject(forKey: name as NSString)
        if let file = place(name) { try? FileManager.default.removeItem(at: file) }
    }

    func deleteAll() {
        cache.removeAllObjects()
        try? FileManager.default.removeItem(at: folder)
    }

    /// The photo files with these names, for the copy a reader saves.
    func files(_ names: [String]) -> [String: Data] {
        names.reduce(into: [:]) { files, name in files[name] = place(name).flatMap { try? Data(contentsOf: $0) } }
    }

    /// Puts back a photo from a saved copy.
    func restore(_ data: Data, as name: String) throws {
        guard let file = place(name), UIImage(data: data) != nil else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}
