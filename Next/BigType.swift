import BookstrataCore
import SwiftUI

// case: bigType
// name: "Big type"
// ground: nil
// drawn by: in the list, `case .bigType: bigType(band)`

extension StyledStack {
    func bigType(_ band: Library.Band) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(band.book.title).font(band.book.design.font(50)).lineLimit(2).minimumScaleFactor(0.5).multilineTextAlignment(.leading)
            if band.finish.day != nil { Text(date(band)).hanken(14, .semibold) }
        }
        .foregroundStyle(band.book.design.ink)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.vertical, 10)
        .background(band.book.design.band)
    }
}
