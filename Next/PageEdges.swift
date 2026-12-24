import BookstrataCore
import SwiftUI

// case: pageEdges
// name: "Page edges"
// ground: .white
// drawn by: in the list, `case .pageEdges: pageEdges(band)`, with 3 points between books

extension StyledStack {
    func pageEdges(_ band: Library.Band) -> some View {
        let paper = Color(hex: 0xF7F3EA)
        return HStack {
            Text(band.book.title).font(band.book.design.font(min(21, height(band.book) * 0.4))).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, 6).padding(.vertical, 1).background(paper)
            Spacer(minLength: 8)
            Text(date(band)).hanken(13, .semibold).lineLimit(1).fixedSize().padding(.horizontal, 6).background(paper)
        }
        .foregroundStyle(Color.ink).padding(.horizontal, 14)
        .frame(height: height(band.book) + 6)
        .background {
            Canvas { canvas, size in
                canvas.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paper))
                for y in stride(from: 8, to: size.height - 6, by: 3) {
                    canvas.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color(hex: 0xDDD5C3)))
                }
                canvas.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: 6)), with: .color(band.book.design.band))
                canvas.fill(Path(CGRect(x: 0, y: size.height - 6, width: size.width, height: 6)), with: .color(band.book.design.band))
            }
        }
        .clipShape(UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4))
        .padding(.trailing, 16)
    }
}
