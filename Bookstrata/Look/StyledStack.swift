import BookstrataCore
import SwiftUI

extension StackStyle {
    var name: String {
        switch self {
        case .bands: String(localized: "Color bands")
        case .loosePile: String(localized: "Loose pile")
        case .bookshelf: String(localized: "Bookshelf")
        }
    }

    /// Behind and below the books. Nil when the last book runs off the screen instead.
    var ground: Color? {
        switch self {
        case .bands: nil
        case .loosePile: Color(hex: 0xDDE1EB)
        case .bookshelf: Color(hex: 0x1D3A8A)
        }
    }
}

/// The finished books, newest first, drawn in one of the stack styles.
struct StyledStack: View {
    let style: StackStyle
    let bands: [Library.Band]
    let width: CGFloat
    let today: Day
    /// A small picture has a few books and a fixed height. Drawing it lazily froze the price page on iOS 18.
    var isPicture = false
    var open: (Book) -> Void = { _ in }
    @ScaledMetric(relativeTo: .headline) private var textScale: CGFloat = 1

    var body: some View {
        switch style {
        case .bookshelf:
            let widths = bands.map { Double(spineWidth($0.book)) }
            pile {
                ForEach(shelves(widths: widths, room: Double(width) - 40, gap: 2), id: \.lowerBound) { books in
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(bands[books]) { band in pick(band) { spine(band.book) } }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20).padding(.top, 20)
                    Color(hex: 0xFFD02E).edgeToEdge.frame(height: 12).shadow(color: .black.opacity(0.35), radius: 6, y: 6)
                }
            }
        default:
            pile {
                ForEach(bands) { band in
                    pick(band) {
                        switch style {
                        case .loosePile: lying(band.book)
                        default: BandView(book: band.book, trailing: date(band))
                        }
                    }
                }
            }
            .padding(.top, style == .loosePile ? 24 : 0)
        }
    }

    @ViewBuilder private func pile(@ViewBuilder _ books: () -> some View) -> some View {
        if isPicture { VStack(spacing: 0, content: books) } else { LazyVStack(spacing: 0, content: books) }
    }

    func pick(_ band: Library.Band, @ViewBuilder _ look: () -> some View) -> some View {
        Button { open(band.book) } label: { look() }.buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([band.book.title, date(band)].filter { !$0.isEmpty }.listed)
            .accessibilityAddTraits(.isButton)
    }

    func date(_ band: Library.Band) -> String { band.finish.day?.short(today: today) ?? "" }
    func height(_ book: Book) -> CGFloat { BandView.height(pages: book.pages) * min(textScale, 1.8) }

    /// The same book always sits the same way.
    private func chance(_ book: Book, _ choices: Int) -> Int {
        book.title.unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 65_521 } % choices
    }

    // MARK: Loose pile

    private func lying(_ book: Book) -> some View {
        let wide = width * (0.66 + CGFloat(chance(book, 25)) / 100)
        let left = 8 + (width - wide - 16) * CGFloat(chance(book, 11)) / 10
        return Text(book.title).font(book.titleFont(min(20, height(book) * 0.42))).lineLimit(1).minimumScaleFactor(0.6)
            .foregroundStyle(book.design.ink).padding(.horizontal, 32)
            .frame(width: wide, height: height(book))
            .background {
                ZStack {
                    book.design.band
                    HStack { book.ribs.frame(width: 7); Spacer(); book.ribs.frame(width: 7) }.padding(.horizontal, 14)
                    LinearGradient(stops: [
                        .init(color: .white.opacity(0.32), location: 0), .init(color: .white.opacity(0.1), location: 0.2),
                        .init(color: .clear, location: 0.55), .init(color: .black.opacity(0.22), location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 7))
            .shadow(color: .black.opacity(0.22), radius: 2, y: 2)
            .frame(width: width - left, alignment: .leading).padding(.leading, left)
    }

    // MARK: Bookshelf

    /// Never narrower than a fingertip.
    private func spineWidth(_ book: Book) -> CGFloat { 44 + CGFloat(min(book.pages ?? 250, 1200)) * 0.03 }

    /// The title runs from top to bottom in both directions of reading.
    private func spine(_ book: Book) -> some View {
        let wide = spineWidth(book)
        let tall = 180 + CGFloat(chance(book, 34))
        return Text(book.title).font(book.titleFont(20)).lineLimit(1).minimumScaleFactor(0.4)
            .foregroundStyle(book.design.ink)
            .frame(width: tall - 48, height: wide - 8).rotationEffect(.degrees(book.title.readsFromRight ? -90 : 90))
            .frame(width: wide, height: tall)
            .background {
                ZStack {
                    book.design.band
                    VStack { book.ribs.frame(height: 5); Spacer(); book.ribs.frame(height: 5) }.padding(.vertical, 12)
                    LinearGradient(stops: [
                        .init(color: .black.opacity(0.28), location: 0), .init(color: .white.opacity(0.26), location: 0.14),
                        .init(color: .clear, location: 0.5), .init(color: .black.opacity(0.3), location: 1),
                    ], startPoint: .leading, endPoint: .trailing)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 3))
            .dynamicTypeSize(...DynamicTypeSize.large)
    }
}
