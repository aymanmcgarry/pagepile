import BookstrataCore
import SwiftUI

// case: coverWall
// name: "Cover wall"
// ground: .ink
// drawn by: `case .coverWall: coverWall`, beside the bookshelf

extension StyledStack {
    var coverWall: some View {
        let cover = (width - 4) / 3
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(cover), spacing: 2), count: 3), spacing: 2) {
            ForEach(bands) { band in pick(band) { CoverView(book: band.book, width: cover) } }
        }
        .background(Color.ink)
    }
}
