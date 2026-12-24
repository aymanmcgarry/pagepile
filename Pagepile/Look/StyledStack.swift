import PagepileCore
import SwiftUI

extension StackStyle {
    var name: String {
        switch self {
        case .bands: "Color bands"
        case .loosePile: "Loose pile"
        case .bookshelf: "Bookshelf"
        case .pageEdges: "Page edges"
        case .coverWall: "Cover wall"
        case .bigType: "Big type"
        case .midnight: "Midnight"
        }
    }

    /// Behind and below the books. Nil when the last book runs off the screen instead.
    var ground: Color? {
        switch self {
        case .bands, .bigType: nil
        case .loosePile: Color(hex: 0xDDE1EB)
        case .bookshelf: Color(hex: 0x1D3A8A)
        case .pageEdges: .white
        case .coverWall: .ink
        case .midnight: Color(hex: 0x0B0C12)
        }
    }
}

/// The finished books, newest first, drawn in one of the stack styles.
struct StyledStack: View {
    let style: StackStyle
    let bands: [Library.Band]
    let width: CGFloat
    let today: Day
    var open: (Book) -> Void = { _ in }
    @ScaledMetric(relativeTo: .headline) private var textScale: CGFloat = 1

    var body: some View {
        switch style {
        case .coverWall:
            let cover = (width - 4) / 3
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(cover), spacing: 2), count: 3), spacing: 2) {
                ForEach(bands) { band in pick(band) { CoverView(book: band.book, width: cover) } }
            }
            .background(Color.ink)
        case .bookshelf:
            let widths = bands.map { Double(spineWidth($0.book)) }
            LazyVStack(spacing: 0) {
                ForEach(shelves(widths: widths, room: Double(width) - 40, gap: 2), id: \.lowerBound) { books in
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(bands[books]) { band in pick(band) { spine(band.book) } }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 20).padding(.top, 20)
                    Color(hex: 0xFFD02E).frame(height: 12).shadow(color: .black.opacity(0.35), radius: 6, y: 6)
                }
            }
        default:
            LazyVStack(spacing: style == .pageEdges ? 3 : 0) {
                ForEach(bands) { band in
                    pick(band) {
                        switch style {
                        case .loosePile: lying(band.book)
                        case .pageEdges: pageEdges(band)
                        case .bigType: bigType(band)
                        case .midnight: midnight(band)
                        default: BandView(book: band.book, trailing: date(band))
                        }
                    }
                }
            }
            .padding(.top, style == .loosePile ? 24 : 0)
        }
    }

    private func pick(_ band: Library.Band, @ViewBuilder _ look: () -> some View) -> some View {
        Button { open(band.book) } label: { look() }.buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([band.book.title, date(band)].filter { !$0.isEmpty }.joined(separator: ", "))
            .accessibilityAddTraits(.isButton)
    }

    private func date(_ band: Library.Band) -> String { band.finish.day?.short(today: today) ?? "" }
    private func height(_ book: Book) -> CGFloat { BandView.height(pages: book.pages) * min(textScale, 1.8) }

    /// The same book always sits the same way.
    private func chance(_ book: Book, _ choices: Int) -> Int {
        book.title.unicodeScalars.reduce(7) { ($0 * 31 + Int($1.value)) % 65_521 } % choices
    }

    // MARK: Loose pile

    private func lying(_ book: Book) -> some View {
        let wide = width * (0.66 + CGFloat(chance(book, 25)) / 100)
        let left = 8 + (width - wide - 16) * CGFloat(chance(book, 11)) / 10
        return Text(book.title).font(book.design.font(min(20, height(book) * 0.42))).lineLimit(1).minimumScaleFactor(0.6)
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

    private func spine(_ book: Book) -> some View {
        let wide = spineWidth(book)
        let tall = 180 + CGFloat(chance(book, 34))
        return Text(book.title).font(book.design.font(20)).lineLimit(1).minimumScaleFactor(0.4)
            .foregroundStyle(book.design.ink)
            .frame(width: tall - 48, height: wide - 8).rotationEffect(.degrees(90))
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

    // MARK: Page edges

    private func pageEdges(_ band: Library.Band) -> some View {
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

    // MARK: Big type

    private func bigType(_ band: Library.Band) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(band.book.title).font(band.book.design.font(50)).lineLimit(2).minimumScaleFactor(0.5).multilineTextAlignment(.leading)
            if band.finish.day != nil { Text(date(band)).hanken(14, .semibold) }
        }
        .foregroundStyle(band.book.design.ink)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.vertical, 10)
        .background(band.book.design.band)
    }

    // MARK: Midnight

    private func midnight(_ band: Library.Band) -> some View {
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
