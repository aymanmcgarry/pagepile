import BookstrataCore
import SwiftUI

/// Step 13. Longer bars mean more pages. Always free.
struct YearView: View {
    enum Sheet: String, Identifiable { case share, settings; var id: String { rawValue } }
    private struct Month: Identifiable { let id: Day }

    @Environment(AppModel.self) private var model
    @State private var year: Int?
    @State private var sheet: Sheet?
    @State private var month: Month?
    @State private var waiting: Waiting?
    @State private var settingGoal = false
    @State private var goal = ""
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let shown = year ?? model.today.year
        let books = YearInBooks(shown, in: model.library)
        let years = YearInBooks.years(in: model.library, current: model.today.year)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    if years.count > 1 {
                        Menu {
                            ForEach(years, id: \.self) { one in Button(one.asYear) { year = one } }
                        } label: {
                            HStack(spacing: 6) {
                                Text(shown.asYear).headline(32)
                                Image(systemName: "chevron.down").font(.system(size: 16, weight: .bold)).foregroundStyle(Color.ink)
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityLabel("Year \(shown.asYear)").accessibilityHint("Shows another year")
                    } else {
                        Text(shown.asYear).headline(32)
                    }
                    Spacer()
                    if books.count > 0 { RoundButton(icon: "square.and.arrow.up", label: String(localized: "Share my year")) { sheet = .share } }
                    RoundButton(icon: "slider.horizontal.3", label: String(localized: "Settings")) { sheet = .settings }
                }
                .padding(.top, 6).belowWindowButtons()
                Button {
                    goal = books.goal.formatted(.number.grouping(.never))
                    settingGoal = true
                } label: {
                    textSize.row(.bottom, spacing: 12) {
                        Text("\(books.count)").font(.hanken(92, .heavy, relativeTo: .largeTitle)).tight(-5).foregroundStyle(Color.brand)
                            .lineLimit(1).minimumScaleFactor(0.5).padding(.vertical, -4)
                        VStack(alignment: .leading, spacing: 0) {
                            Text("of \(books.goal.books)").hanken(19, .bold).foregroundStyle(Color.ink)
                            Text(books.pagesPerBook.map { [books.pages.pages, String(localized: "\($0) a book")].listed } ?? String(localized: "Tap to change your goal")).hanken(16).foregroundStyle(Color.quiet)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).padding(.top, 14)
                .accessibilityElement(children: .combine).accessibilityHint("Changes your goal")
                ProgressLine(value: books.goalProgress, height: 8, track: Color(hex: 0xE3E5EC)).padding(.vertical, 18)
                if let last = MonthInBooks.months(in: model.library).first(where: { $0.year == shown }) { monthButton(last) }
                YearBars(books: books)
            }
            .padding(.horizontal, 20).padding(.bottom, 100)
        }
        .background(Color.white)
        .alert("How many books a year?", isPresented: $settingGoal) {
            switch BoxTrial.way {
            case 5: TextField("Books", text: $goal).keyboardType(.numberPad).multilineTextAlignment(.center)
            case 6: TextField("Books", text: $goal)
            case 7: TextField("Books", text: $goal).keyboardType(.numberPad).multilineTextAlignment(.trailing)
            case 8: TextField("Books", text: $goal).keyboardType(.numberPad).environment(\.layoutDirection, .leftToRight)
            case 9: TextField("Books", text: $goal, prompt: nil).keyboardType(.asciiCapableNumberPad)
            default: TextField("Books", text: $goal).keyboardType(.numberPad)
            }
            Button("Cancel", role: .cancel) {}
            Button("Set") { if let number = Int(typed: goal), number > 0 { model.change { $0.goal = number } } }
        }
        .fullScreenCover(item: $sheet) { sheet in
            switch sheet {
            case .share: ShareYearView(year: shown)
            case .settings: SettingsView()
            }
        }
        .fullScreenCover(item: $month) { MonthView(month: $0.id) }
        .fullScreenCover(item: $waiting) { waiting in
            PaidView(waiting: waiting) { if case .month(let day) = waiting { month = Month(id: day) } }
        }
    }

    /// Opens the newest month of the year. The others are one tap further.
    private func monthButton(_ day: Day) -> some View {
        let design = MonthInBooks(day, in: model.library).bands.last?.book.design ?? Design.all[7]
        return Button {
            if model.unlimited { month = Month(id: day) } else { waiting = .month(day) }
        } label: {
            HStack(spacing: 10) {
                textSize.row(spacing: 10) {
                    Text("\(day.monthName) in books").hanken(17, .bold).frame(maxWidth: .infinity, alignment: .leading)
                    if !model.unlimited { Text("Unlimited").hanken(14, .semibold) }
                }
                Image(systemName: "chevron.forward").font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(design.ink).padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 50)
            .background(design.band, in: RoundedRectangle(cornerRadius: 12)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).padding(.bottom, 14)
    }
}

private struct YearBars: View {
    let books: YearInBooks
    @Environment(\.dynamicTypeSize) private var textSize
    /// Room for the longest month name, growing with the letters.
    @ScaledMetric(relativeTo: .body) private var nameWidth: CGFloat = 44
    @ScaledMetric(relativeTo: .headline) private var scaledBar: CGFloat = 37

    var body: some View {
        let large = textSize.isAccessibilitySize
        let bar = min(max(37, scaledBar), 64)
        // Always twelve months, whichever calendar the iPhone is set to.
        let names = YearBars.months
        // A year of long books still fits: the fullest month sets the scale, down to a sensible size.
        let fullest = books.months.map { $0.reduce(0) { $0 + YearBars.weight($1.book) } }.max() ?? 0
        VStack(spacing: large ? 14 : 3) {
            ForEach(0..<12, id: \.self) { month in
                // With very large letters the name stands above its bar.
                textSize.row(spacing: 0) {
                    Text(names[month]).hanken(14, .semibold).foregroundStyle(books.months[month].isEmpty ? Color.quiet : Color.ink).lineLimit(1).fixedSize()
                        .frame(width: large ? nil : nameWidth * (Arabic.isOn ? 1.55 : 1), alignment: .leading)
                    if books.months[month].isEmpty {
                        Capsule().fill(Color(hex: 0xC9CBD6)).frame(width: 10, height: 3)
                        Spacer(minLength: 0)
                    } else {
                        GeometryReader { space in
                            HStack(spacing: 2) {
                                ForEach(books.months[month]) { band in
                                    let gaps = CGFloat(books.months[month].count - 1) * 2
                                    let width = max(3, (space.size.width - gaps) * YearBars.weight(band.book) / max(700, fullest))
                                    Text(band.book.title).font(band.book.titleFont(14)).lineLimit(1).truncationMode(.tail)
                                        .foregroundStyle(band.book.design.ink).padding(.leading, 9).opacity(width > 44 ? 1 : 0)
                                        .frame(width: width, height: bar, alignment: .leading).background(band.book.design.band).clipped()
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(height: bar)
                    }
                }
                .frame(minHeight: 37)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(names[month])
                .accessibilityValue(books.months[month].isEmpty ? String(localized: "No books") : books.months[month].map(\.book.title).listed)
            }
        }
    }

    private static let months: [String] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        return calendar.shortStandaloneMonthSymbols
    }()

    /// Books with no page count get a middling bar.
    static func weight(_ book: Book) -> CGFloat { CGFloat(max(60, book.pages ?? 250)) }
}

/// Step 14. Makes one picture and hands it to the normal iPhone share sheet.
struct ShareYearView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let year: Int
    @State private var titles = true
    @State private var picture: UIImage?

    var body: some View {
        let books = YearInBooks(year, in: model.library)
        VStack(spacing: 0) {
            TopBar(title: String(localized: "Share my year"), fill: .white) { dismiss() }
            GeometryReader { space in
                let scale = min((space.size.width - 80) / ShareCard.size.width, (space.size.height - 40) / ShareCard.size.height)
                ShareCard(books: books, titles: titles).scaleEffect(scale)
                    .frame(width: ShareCard.size.width * scale, height: ShareCard.size.height * scale)
                    .clipShape(RoundedRectangle(cornerRadius: 12)).shadow(color: .black.opacity(0.16), radius: 16, y: 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("A picture of your \(year.asYear): \([books.count.books, books.pages.pages].listed)")
            Toggle(isOn: $titles) { Text("Show book titles").hanken(17, .bold) }.tint(Color.brand).frame(minHeight: 52).padding(.horizontal, 20)
            Group {
                if let picture {
                    let image = Image(uiImage: picture)
                    ShareLink(item: image, preview: SharePreview("My \(Day(year: year, month: 1, day: 1)!.yearName) in books", image: image)) { Text("Share picture") }.buttonStyle(.main)
                } else {
                    Button("Share picture") {}.buttonStyle(.main).disabled(true)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 10)
        }
        .foregroundStyle(Color.ink)
        .background(Color(hex: 0xE9EBF1))
        .task(id: titles) {
            let renderer = ImageRenderer(content: ShareCard(books: books, titles: titles).environment(\.layoutDirection, Arabic.direction))
            renderer.scale = 3
            renderer.isOpaque = true
            picture = renderer.uiImage
        }
    }
}

struct ShareCard: View {
    static let size = CGSize(width: 360, height: 560)
    /// More than this and the bands get too thin to read, so the picture says how many more there are.
    private static let most = 24
    let books: YearInBooks
    let titles: Bool

    var body: some View {
        let shown = Array(books.bands.prefix(ShareCard.most))
        let more = books.count - shown.count
        let room: CGFloat = 560 - 190 - 70
        let total = shown.reduce(0) { $0 + BandView.height(pages: $1.book.pages) }
        let scale = min(1, room / max(1, total))
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("My \(Day(year: books.year, month: 1, day: 1)!.yearName) in books").font(.hanken(fixed: 20, .bold))
                HStack(alignment: .bottom, spacing: 12) {
                    Text("\(books.count)").font(.hanken(fixed: 108, .heavy)).tight(-6).foregroundStyle(Color.brand).padding(.vertical, -5)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(books.count == 1 ? String(localized: "book") : String(localized: "books")).font(.hanken(fixed: 20, .bold))
                        Text(books.pages.pages).font(.hanken(fixed: 17, .medium)).foregroundStyle(Color.quiet)
                    }
                }
                .padding(.top, 14)
            }
            .foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 14)
            Spacer(minLength: 0)
            ForEach(shown) { band in
                let height = BandView.height(pages: band.book.pages) * scale
                HStack {
                    if titles { Text(band.book.title).font(band.book.titleFont(min(17, height * 0.62), onCover: false)).lineLimit(1).minimumScaleFactor(0.6) }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(band.book.design.ink).padding(.horizontal, 24).frame(height: height).background { BandFill(color: band.book.design.band) }
            }
            let last = shown.last?.book.design
            HStack {
                Text("Bookstrata")
                Spacer()
                if more > 0 { Text("and \(more) more") }
            }
            .font(.hanken(fixed: 17, .heavy)).foregroundStyle(last?.ink ?? .ink).padding(.horizontal, 24).padding(.bottom, 16)
            .frame(height: 70, alignment: .bottom).background(last?.band ?? .white)
        }
        .frame(width: ShareCard.size.width, height: ShareCard.size.height).background(Color.white)
        .dynamicTypeSize(.large)
    }
}
