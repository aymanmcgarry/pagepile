import BookstrataCore
import SwiftUI

// case: midnight
// name: "Midnight"
// ground: Color(hex: 0x0B0C12)
// drawn by: in the list, `case .midnight: midnight(band)`

extension StyledStack {
    func midnight(_ band: Library.Band) -> some View {
        HStack(spacing: 12) {
            Text(band.book.title).font(band.book.design.font(min(22, height(band.book) * 0.48))).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Text(date(band)).hanken(13, .semibold).lineLimit(1).fixedSize().foregroundStyle(Color(hex: 0xB9BBC8))
        }
        .foregroundStyle(band.book.glow).padding(.horizontal, 20)
        .frame(height: height(band.book))
        .background(Color(hex: 0x0B0C12))
        // The line is as long as the book.
        .overlay(alignment: .bottomLeading) {
            ZStack(alignment: .leading) {
                Color.white.opacity(0.13).frame(height: 1)
                band.book.glow.frame(width: width * CGFloat(min(band.book.pages ?? 250, 900)) / 900, height: 3)
            }
        }
    }
}

extension Book {
    /// The band color, light enough to read on black.
    var glow: Color { Color(hex: ([0x5FB4F0, 0xFF7B66, 0xFFB3CB, 0xC8F04B, 0xFF5A5A, 0x7F90FF, 0xE6E9EF, 0xFFD02E, 0x35C3D0, 0x3FC795, 0xB58BE0, 0x7BD08F, 0x5CC3E4, 0xFF9A5C] as [UInt32])[coverIndex]) }
}
