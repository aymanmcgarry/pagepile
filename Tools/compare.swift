// Compares today's pictures of each screen with the ones a person has looked at, to catch a page that moved by accident.
//   swift Tools/compare.swift APPROVED_FOLDER NEW_FOLDER      names each picture that changed
import CoreGraphics
import Foundation
import ImageIO

let width = 200
func small(_ file: String) -> (pixels: [UInt8], height: Int)? {
    guard let source = CGImageSourceCreateWithURL(URL(filePath: file) as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
    let height = image.height * width / image.width
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    guard let page = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    page.interpolationQuality = .high
    page.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return (pixels, height)
}

let approved = CommandLine.arguments[1], new = CommandLine.arguments[2]
var changed = 0, same = 0
for name in try FileManager.default.contentsOfDirectory(atPath: approved).sorted() where name.hasSuffix(".jpg") {
    guard let a = small("\(approved)/\(name)"), let b = small("\(new)/\(name)"), a.height == b.height else {
        print("CHANGED \(name): missing or another size")
        changed += 1
        continue
    }
    // The picture in squares of 10 by 10. One square that looks different is enough.
    var worst = 0, place = (0, 0), squares = 0
    // The words that Apple's keyboard suggests are different every time.
    let skipped = name.hasSuffix("note.jpg") ? a.height * 60 / 100 ..< a.height * 68 / 100 : 0..<0
    for top in stride(from: 0, to: a.height - 9, by: 10) where !skipped.contains(top) {
        for left in stride(from: 0, to: width - 9, by: 10) {
            var sum = 0
            for y in top..<top + 10 { for x in left..<left + 10 { for color in 0..<3 { sum += abs(Int(a.pixels[(y * width + x) * 4 + color]) - Int(b.pixels[(y * width + x) * 4 + color])) } } }
            let mean = sum / 300
            if mean > 8 { squares += 1 }
            if mean > worst { (worst, place) = (mean, (left * 100 / width, top * 100 / a.height)) }
        }
    }
    if squares > 0 { print("CHANGED \(name): \(squares) places, most at \(place.0)% across and \(place.1)% down (\(worst))"); changed += 1 } else { same += 1 }
}
print("pictures as approved: \(same), changed: \(changed)")
exit(changed == 0 ? 0 : 1)
