import BookstrataCore
import SwiftUI

/// One month of the reader's own books as a page to keep or share.
struct MonthView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var month: Day
    @State private var picture: UIImage?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let books = MonthInBooks(month, in: model.library)
        VStack(spacing: 0) {
            TopBar(title: String(localized: "\(month.monthName) in books"), fill: .white) { dismiss() }
            GeometryReader { space in
                let scale = min((space.size.width - 56) / MonthCard.size.width, (space.size.height - 36) / MonthCard.size.height)
                MonthPicture(books: books, today: model.today, scale: scale).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Menu {
                ForEach(MonthInBooks.months(in: model.library), id: \.self) { one in Button(one.monthAndYear) { month = one } }
            } label: {
                HStack(spacing: 6) {
                    textSize.row(spacing: 6) {
                        Text("Month").hanken(17, .bold).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)
                        // The longest month wraps or shrinks a little with the largest letters, and is never cut off.
                        Text(month.monthAndYear).hanken(17, .semibold).lineLimit(2).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                    }
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(Color.brand).frame(minHeight: 52).contentShape(Rectangle())
            }
            .padding(.horizontal, 20)
            Group {
                if let picture {
                    let image = Image(uiImage: picture)
                    ShareLink(item: image, preview: SharePreview("\(month.monthAndYear) in books", image: image)) { Text("Share picture") }.buttonStyle(.main)
                } else {
                    Button("Share picture") {}.buttonStyle(.main).disabled(true)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 10)
        }
        .foregroundStyle(Color.ink)
        .background(Color(hex: 0xE9EBF1))
        .lightScreen()
        .task(id: month) {
            let renderer = ImageRenderer(content: MonthCard(books: MonthInBooks(month, in: model.library), today: model.today).environment(model))
            renderer.scale = 3
            renderer.isOpaque = true
            picture = renderer.uiImage
        }
    }
}

/// The card at any size, read out as one thing.
struct MonthPicture: View {
    let books: MonthInBooks
    let today: Day
    let scale: CGFloat

    var body: some View {
        MonthCard(books: books, today: today).scaleEffect(scale)
            .frame(width: MonthCard.size.width * scale, height: MonthCard.size.height * scale)
            .clipShape(RoundedRectangle(cornerRadius: 14 * scale)).shadow(color: .black.opacity(0.16), radius: 16, y: 12)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((["\(books.month.monthAndYear): " + [books.count.books, books.pages.pages].listed]
                + MonthCard.facts(books, today: today).map { [$0.label, $0.value].listed }).joined(separator: ". "))
    }
}

struct MonthCard: View {
    static let size = CGSize(width: 360, height: 560)
    let books: MonthInBooks
    let today: Day

    var body: some View {
        let design = (books.lovedMost ?? books.bands.last?.book)?.design ?? Design.all[7]
        // Moby Dick's cover color is as dark as its deep one, so the panel uses the lighter of the pair.
        let panel = design.deep == design.band ? design.level : design.deep
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(books.month.yearName) in books").font(fixed("Bold", 17))
                Text(books.month.monthName).font(fixed("ExtraBold", 62)).tracking(-3).lineLimit(1).minimumScaleFactor(0.5)
                covers.padding(.top, 14)
                Spacer(minLength: 0)
            }
            .foregroundStyle(design.ink).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.horizontal, 24).padding(.top, 22)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 26) {
                    number(books.count.formatted(), books.count == 1 ? String(localized: "book") : String(localized: "books"))
                    if books.pages > 0 { number(books.pages.formatted(), String(localized: "pages")) }
                    if let stars = books.averageStars { number(stars.formatted(.number.precision(.fractionLength(0...1))), String(localized: "stars")) }
                }
                Color.white.opacity(0.3).frame(height: 1).padding(.vertical, 10)
                ForEach(MonthCard.facts(books, today: today), id: \.label) { fact in
                    HStack(spacing: 16) {
                        Text(fact.label).fixedSize()
                        Spacer(minLength: 0)
                        Text(fact.value).font(fixed("Bold", 15)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .font(fixed("Medium", 15)).padding(.vertical, 3)
                }
                Text("Bookstrata").font(fixed("ExtraBold", 15)).padding(.top, 10)
            }
            .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.top, 16).padding(.bottom, 18)
            .background(panel)
        }
        .frame(width: MonthCard.size.width, height: MonthCard.size.height).background(design.band)
        .dynamicTypeSize(.large)
    }

    /// Up to three big covers, or up to ten small ones.
    @ViewBuilder private var covers: some View {
        let shown = books.bands.suffix(10)
        if shown.count <= 3 {
            HStack(spacing: 8) { ForEach(shown) { CoverView(book: $0.book, width: shown.count == 3 ? 98 : 116) } }
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(56), spacing: 8), count: 5), alignment: .leading, spacing: 8) {
                ForEach(shown) { CoverView(book: $0.book, width: 56) }
            }
        }
    }

    private func number(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(fixed("ExtraBold", 44)).tracking(-2).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(fixed("Medium", 15))
        }
    }

    private func fixed(_ weight: String, _ size: CGFloat) -> Font { .custom("HankenGrotesk-\(weight)", fixedSize: size) }

    /// Only what the reader's own books can say.
    static func facts(_ books: MonthInBooks, today: Day) -> [(label: String, value: String)] {
        var facts: [(label: String, value: String)] = []
        if let book = books.lovedMost { facts.append((String(localized: "Loved most"), book.title)) }
        if books.count > 1, let book = books.longest, let pages = book.pages { facts.append((String(localized: "Longest"), [book.title, pages.pages].listed)) }
        if let (book, days) = books.fastest { facts.append((books.count > 1 ? String(localized: "Fastest") : String(localized: "Read in"), books.count > 1 ? [book.title, days.days].listed : days.days)) }
        // A month that is still going would look worse than it is.
        if books.month != today.firstOfMonth, books.countBefore > 0 {
            let change = books.count - books.countBefore
            let before = books.month.addingMonths(-1).monthInside
            facts.append((String(localized: "Next to \(before)"), change == 0 ? String(localized: "The same number") : change > 0 ? String(localized: "\(change.books) more") : String(localized: "\((-change).books) fewer")))
        }
        return facts
    }
}
