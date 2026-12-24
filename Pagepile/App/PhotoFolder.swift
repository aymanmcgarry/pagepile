import UIKit

/// The reader's own cover photos, kept as small files next to the library.
@MainActor
final class PhotoFolder {
    private let folder: URL
    private let cache = NSCache<NSString, UIImage>()

    init(folder: URL) { self.folder = folder }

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
        guard let image = UIImage(contentsOfFile: folder.appending(path: name).path(percentEncoded: false)) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }

    func delete(_ name: String) {
        cache.removeObject(forKey: name as NSString)
        try? FileManager.default.removeItem(at: folder.appending(path: name))
    }
}
