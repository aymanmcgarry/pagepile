import BookstrataCore
import StoreKit
import SwiftUI

struct HomeView: View {
    enum Tab { case books, year }
    enum Sheet: Identifiable {
        case add, search, styles, page(Book.ID), detail(Book.ID)
        var id: String {
            switch self {
            case .add: "add"
            case .search: "search"
            case .styles: "styles"
            case .page(let id): "page\(id)"
            case .detail(let id): "detail\(id)"
            }
        }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.requestReview) private var requestReview
    @State var tab = Tab.books
    @State var showsList = false
    @State private var sheet: Sheet?
    @State private var waiting: Waiting?

    var body: some View {
        Group {
            switch tab {
            case .books where showsList: WantToReadView(showsList: $showsList, sheet: $sheet, waiting: $waiting)
            case .books: StackView(showsList: $showsList, sheet: $sheet)
            case .year: YearView()
            }
        }
        .background(Color.white)
        .overlay(alignment: .bottom) { tabs }
        .lightScreen()
        .fullScreenCover(item: $sheet) { sheet in
            switch sheet {
            case .add: AddFlow()
            case .search: SearchBooksView()
            case .styles: StylesView()
            case .page(let id): PageView(id: id)
            case .detail(let id): BookDetailView(id: id)
            }
        }
        .fullScreenCover(item: $waiting) { PaidView(waiting: $0) }
        .showsProblems(model)
        .task(id: model.results) {
            guard model.results > 0 else { return }
            // Let the reader see their stack first.
            try? await Task.sleep(for: .seconds(1.5))
            guard isAtRest else { return }
            // Only ever one of the two.
            if model.priceIsNews {
                await model.store.load()
                if isAtRest, model.store.price != nil { waiting = .firstResult }
            } else if model.ratingIsDue {
                requestReview()
            }
        }
    }

    /// Nothing else is open and the reader is still looking at their books.
    private var isAtRest: Bool { !Task.isCancelled && sheet == nil && waiting == nil && tab == .books && model.problem == nil }

    private var tabs: some View {
        HStack {
            HStack(spacing: 0) {
                tabButton(String(localized: "Books"), "books.vertical.fill", .books)
                tabButton(String(localized: "Year"), "chart.bar.fill", .year)
            }
            .padding(4)
            .background(.white.opacity(0.95), in: Capsule())
            .shadow(color: .black.opacity(0.18), radius: 12, y: 6)
            Spacer()
            Button { sheet = .add } label: {
                Image(systemName: "plus").font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 62, height: 62).background(Color.ink, in: Circle())
                    // Keeps its edge on the dark stack styles.
                    .overlay { Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1.5) }
                    .shadow(color: .black.opacity(0.22), radius: 10, y: 6)
            }
            .accessibilityLabel("Add a book")
        }
        .padding(.horizontal, 20).padding(.bottom, 4)
    }

    private func tabButton(_ title: String, _ icon: String, _ value: Tab) -> some View {
        Button {
            // Tapping Books again from the want-to-read list goes back to the stack.
            if tab == value { showsList = false }
            tab = value
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 19, weight: .semibold))
                Text(title).font(.custom("HankenGrotesk-Bold", fixedSize: 11))
            }
            .foregroundStyle(tab == value ? Color.brand : Color.quiet)
            .frame(width: 92, height: 54)
            .background(tab == value ? Color.brandSoft : .clear, in: Capsule())
            .contentShape(Capsule())
        }
        .accessibilityAddTraits(tab == value ? .isSelected : [])
    }
}

/// The title row on the main screens, with the free count under it.
struct HomeHeader<Buttons: View>: View {
    let title: String
    let note: String?
    /// Opens the stack styles, when this is the stack.
    var restyle: (() -> Void)?
    @ViewBuilder let buttons: Buttons
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            textSize.row(spacing: 8) {
                Text(title).headline(32).lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .leading).layoutPriority(-1)
                HStack(spacing: 8) { buttons }
            }
            textSize.row(spacing: 12) {
                if let note { Text(note).hanken(15, .semibold).foregroundStyle(Color.quiet) }
                Spacer(minLength: 0)
                if let restyle {
                    Button(action: restyle) {
                        Text("Style").hanken(15, .bold).foregroundStyle(Color.brand).frame(minWidth: 44, minHeight: 44, alignment: .trailing).contentShape(Rectangle())
                    }
                    .accessibilityHint("Changes how your stack looks")
                }
            }
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, restyle == nil ? 12 : 2).belowWindowButtons()
        // With the largest letters the header reaches past the white half of the page.
        .background(Color.white)
    }
}

struct PillButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).hanken(15, .bold).foregroundStyle(Color.ink).lineLimit(1).fixedSize()
                .padding(.horizontal, 16).frame(minHeight: 44).background(Color.panel, in: Capsule())
        }
    }
}

/// Steps 8 and 11. The book being read on top, finished books stacked below.
struct StackView: View {
    @Environment(AppModel.self) private var model
    @Binding var showsList: Bool
    @Binding var sheet: HomeView.Sheet?

    var body: some View {
        let stack = model.library.stack
        let style = model.style
        let ground = stack.isEmpty ? Color(hex: 0xDDE0EA) : style.ground ?? stack.last?.book.design.band ?? .white
        GeometryReader { space in
            ScrollView {
                VStack(spacing: 0) {
                    HomeHeader(title: String(localized: "My stack"), note: note(stack.count), restyle: stack.isEmpty ? nil : { sheet = .styles }) {
                        PillButton(title: String(localized: "Want to read")) { showsList = true }
                        RoundButton(icon: "magnifyingglass", label: String(localized: "Search my books")) { sheet = .search }
                    }
                    ForEach(model.library.reading) { book in ReadingRow(book: book) { sheet = .page(book.id) } }
                    if stack.isEmpty {
                        empty
                    } else {
                        StyledStack(style: style, bands: stack, width: space.size.width, today: model.today) { sheet = .detail($0.id) }
                            .background { style.ground?.edgeToEdge }
                        // The bottom book runs off the screen, like the bottom of a real pile.
                        ground.edgeToEdge.frame(minHeight: 110, maxHeight: .infinity).padding(.top, style == .bands ? -5 : 0)
                    }
                }
                .frame(minHeight: space.size.height)
            }
        }
        .background { VStack(spacing: 0) { Color.white; ground }.ignoresSafeArea() }
    }

    private func note(_ finished: Int) -> String? {
        guard let count = model.freeCount else { return finished == 0 ? nil : String(localized: "\(finished) finished") }
        return finished == 0 || model.isPastFree ? count : [String(localized: "\(finished) finished"), count].listed
    }

    private var empty: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                if model.library.reading.isEmpty {
                    Text("Your stack starts with one book").headline(36)
                    Text("Tap the plus to add it.").hanken(17).foregroundStyle(Color.quiet)
                } else {
                    Text("Finish it and it lands here").headline(36)
                    Text("Tap Update when you’ve read some.").hanken(17).foregroundStyle(Color.quiet)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.vertical, 44)
            Spacer(minLength: 0)
            ForEach([(46, 0xF7F8FA), (38, 0xF1F2F6), (52, 0xEBEDF3), (40, 0xE4E6EE), (110, 0xDDE0EA)] as [(CGFloat, UInt32)], id: \.1) { height, color in
                Color(hex: color).edgeToEdge.frame(height: height)
            }
        }
        .frame(maxHeight: .infinity)
        .background(Color.white)
    }
}

struct ReadingRow: View {
    let book: Book
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Button(action: action) {
            textSize.row(spacing: 18) {
                CoverView(book: book, width: 92)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Reading now").hanken(15, .semibold).foregroundStyle(Color.quiet)
                    Text(book.title).hanken(22, .heavy).tracking(-0.5).foregroundStyle(Color.ink).lineLimit(textSize.isAccessibilitySize ? 5 : 2)
                    Text(book.pages.map { String(localized: "Page \(book.page) of \($0)") } ?? String(localized: "Page \(book.page)")).hanken(15).foregroundStyle(Color.quiet).padding(.vertical, 4)
                    if let progress = book.progress { ProgressLine(value: progress).padding(.vertical, 6) }
                    Text("Update").hanken(15, .bold).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 40)
                        .background(Color.brand, in: RoundedRectangle(cornerRadius: 10)).padding(.top, 5)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 20).padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(Color.panel)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Updates your page")
    }
}

/// Step 15. Free with no limit, until a book is started.
struct WantToReadView: View {
    @Environment(AppModel.self) private var model
    @Binding var showsList: Bool
    @Binding var sheet: HomeView.Sheet?
    @Binding var waiting: Waiting?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let books = model.library.wantToRead
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HomeHeader(title: String(localized: "Want to read"), note: note(books.count)) {
                    PillButton(title: String(localized: "My stack")) { showsList = false }
                    RoundButton(icon: "magnifyingglass", label: String(localized: "Search my books")) { sheet = .search }
                }
                if books.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Nothing waiting").headline(36)
                        Text("Add books here for later. This list is always free.").hanken(17).foregroundStyle(Color.quiet)
                    }
                    .padding(20).padding(.top, 24)
                }
                LazyVStack(spacing: 0) {
                    ForEach(books) { book in
                        row(book)
                        Color.line.frame(height: 1)
                    }
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 100)
        }
    }

    private func note(_ count: Int) -> String? {
        let waiting = count == 0 || model.isPastFree ? nil : String(localized: "\(count) waiting")
        let parts = [waiting, model.freeCount].compactMap { $0 }
        return parts.isEmpty ? nil : parts.listed
    }

    private func row(_ book: Book) -> some View {
        textSize.row(spacing: 16) {
            Button { sheet = .detail(book.id) } label: {
                textSize.row(spacing: 16) {
                    CoverView(book: book, width: 72)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.title).hanken(20, .bold).tracking(-0.5).foregroundStyle(Color.ink).lineLimit(textSize.isAccessibilitySize ? 6 : 3)
                        if !book.author.isEmpty { Text(book.author).hanken(16).foregroundStyle(Color.quiet) }
                        if let pages = book.pages { Text(pages.pages).hanken(15).foregroundStyle(Color.quiet) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button {
                if model.hasRoom { model.finish(.start(book)) } else { waiting = .start(book) }
            } label: {
                Text("Start").hanken(16, .bold).foregroundStyle(.white).padding(.horizontal, 18).frame(minHeight: 44)
                    .background(Color.brand, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("Start \(book.title)")
        }
        .padding(.vertical, 16)
    }
}

struct SearchBooksView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var chosen: Book?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 16) {
            TopBar(title: String(localized: "Search my books")) { dismiss() }
            SearchField(text: $text, prompt: String(localized: "Title or author")).focused($focused).padding(.horizontal, 16)
            ScrollView {
                LazyVStack(spacing: 0) {
                    let found = model.library.search(text)
                    if found.isEmpty, !text.trimmingCharacters(in: .whitespaces).isEmpty {
                        Text("None of your books match.").hanken(17).foregroundStyle(Color.quiet).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 20)
                    }
                    ForEach(found) { book in
                        Button { chosen = book } label: { BookRow(book: book, note: note(book)).frame(height: 50) }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(Color.white)
        .onAppear { focused = true }
        .fullScreenCover(item: $chosen) { book in
            if book.shelf == .reading { PageView(id: book.id) } else { BookDetailView(id: book.id) }
        }
    }

    private func note(_ book: Book) -> String {
        switch book.shelf {
        case .wantToRead: String(localized: "Want to read")
        case .reading: String(localized: "Reading, page \(book.page)")
        case .finished: book.latestFinish?.day.map { String(localized: "Finished \($0.short(today: model.today))") } ?? String(localized: "Finished")
        }
    }
}

struct SearchField: View {
    @Binding var text: String
    let prompt: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 18, weight: .bold)).foregroundStyle(Color.quiet).accessibilityHidden(true)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Color.quiet)).font(.hanken(19, .semibold)).foregroundStyle(Color.ink)
                .autocorrectionDisabled().submitLabel(.search).accessibilityLabel(prompt)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Color.quiet).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Clear").padding(.trailing, -12)
            }
        }
        .padding(.horizontal, 14).frame(minHeight: 54).background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct BookRow: View {
    let book: Book
    let note: String
    var icon: String?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        HStack(spacing: 14) {
            CoverView(book: book, width: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title).hanken(18, .bold).tracking(-0.3).foregroundStyle(Color.ink).lineLimit(textSize.isAccessibilitySize ? 6 : 2)
                Text(note).hanken(15).foregroundStyle(Color.quiet).lineLimit(textSize.isAccessibilitySize ? 6 : 2)
            }
            .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            if let icon {
                Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(Color.brand)
                    .frame(width: 44, height: 44).background(Color.brandSoft, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .padding(.vertical, 9).contentShape(Rectangle())
    }
}
