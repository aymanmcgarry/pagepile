import BookstrataCore
import StoreKit
import SwiftUI

/// Steps 16 and 17. The thing the reader was about to do, then what the plan gives, then the price.
struct PaidView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let waiting: Waiting
    /// Called after the waiting thing is done, so the screens underneath can close too.
    var done: () -> Void = {}
    @State var bought = false
    /// A small iPhone, where the whole pile would push the thank-you words under the button.
    @State private var short = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).headline(30)
                            if !bought, let reason { Text(reason).hanken(16).foregroundStyle(Color.quiet) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if !bought { RoundButton(icon: "xmark", label: String(localized: "Close")) { dismiss() } }
                    }
                    .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 12).belowWindowButtons()
                    picture
                    if bought {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(thanks).headline(39)
                            Text(next).hanken(17).foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 20).padding(.top, 20)
                    } else {
                        gets.padding(.horizontal, 20).padding(.top, 12)
                        // The largest text sizes need the whole screen to scroll.
                        if textSize.isAccessibilitySize { buy }
                    }
                }
                .padding(.bottom, 16)
            }
            if bought {
                Button(onward) { dismiss(); done() }.buttonStyle(.main).padding(20)
            } else if !textSize.isAccessibilitySize {
                buy
            }
        }
        .background(Color.white)
        .onGeometryChange(for: Bool.self) { $0.size.height < 700 } action: { short = $0 }
        .lightScreen()
        // A parent's approval, or Apple finishing a held-up payment, can arrive while this is open.
        .onChange(of: model.unlimited) { _, unlimited in if unlimited { finish() } }
        .showsProblems(model)
    }

    private var buy: some View {
        BuyButtons(later: model.library.freeBooksUsed > Library.freeBooks ? String(localized: "Not now") : String(localized: "Not now, keep my 10 free"), onBuy: finish) { dismiss() }
    }

    private func finish() {
        guard !bought else { return }
        // If saving fails the reader sees why, and the plan is kept either way.
        if model.finish(waiting) { withAnimation(.easeOut(duration: 0.35)) { bought = true } }
    }

    // MARK: Words

    private var title: String {
        if bought { return String(localized: "Unlimited is on") }
        return switch waiting {
        case .style(let style): style.name
        case .month(let month): String(localized: "\(month.monthName) in books")
        case .firstResult: String(localized: "All your books, one stack")
        default: String(localized: "Keep stacking")
        }
    }

    private var reason: String? {
        switch waiting {
        case .style, .month: String(localized: "Part of Bookstrata Unlimited.")
        case .firstResult: String(localized: "Your first 10 are free. Unlimited makes room for every book you ever read.")
        default: String(localized: "Your 10 free books are used.")
        }
    }

    private var thanks: String {
        switch waiting {
        case .style(let style): String(localized: "\(style.name) is yours.")
        case .month: String(localized: "Your months are ready.")
        case .firstResult: String(localized: "Every book fits now.")
        default: waiting.book.map { String(localized: "\($0.title) is in.") } ?? String(localized: "Everything is in.")
        }
    }

    private var next: String {
        switch waiting {
        case .style: String(localized: "Thank you. Change it any time with Style on My stack.")
        case .month: String(localized: "Thank you. Find them on the Year tab, one for every month you finish a book.")
        default: String(localized: "Thank you. \(StackStyle.newest.name) is ready too. Tap Style on My stack.")
        }
    }

    private var onward: String {
        switch waiting {
        case .style, .firstResult: String(localized: "See my stack")
        case .month(let month): String(localized: "See \(month.monthName)")
        default: waiting.book?.shelf == .finished ? String(localized: "See my stack") : String(localized: "Start reading")
        }
    }

    // MARK: Pictures

    @ViewBuilder private var picture: some View {
        switch waiting {
        case .style(let style):
            StylePicture(style: style, height: bought ? 300 : 210).padding(.horizontal, 20)
        case .month(let month):
            MonthPicture(books: MonthInBooks(month, in: model.library), today: model.today, scale: bought ? 0.6 : 0.42).frame(maxWidth: .infinity).padding(.bottom, 8)
        case .firstResult:
            StylePicture(style: .newest, height: bought ? 300 : 190).padding(.horizontal, 20)
        default:
            // The waiting book is saved once paid for, so leave it out of the pile below it.
            let pile = self.pile
            if let book = waiting.book { top(book, number: pile.count + 1) }
            ForEach(pile.prefix(bought && short ? 7 : 11), id: \.book.id) { book, note in
                if bought {
                    BandView(book: book, trailing: note, height: 23 + CGFloat(min(book.pages ?? 250, 900)) * 0.025, titleSize: 16).dynamicTypeSize(.large).accessibilityHidden(true)
                } else {
                    BandFill(color: book.design.band).frame(height: 9 + CGFloat(min(book.pages ?? 250, 900)) * 0.012).accessibilityHidden(true)
                }
            }
        }
    }

    @ViewBuilder private func top(_ book: Book, number: Int) -> some View {
        if bought {
            BandView(book: book, trailing: String(localized: "Book \(number)"), height: 76, titleSize: 28)
        } else {
            textSize.row(spacing: 8) {
                Text(book.title).font(book.design.font(21)).lineLimit(textSize.isAccessibilitySize ? 3 : 1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, alignment: .leading)
                Text("Book \(number)").hanken(15, .bold)
            }
            .foregroundStyle(Color.ink).padding(.horizontal, 14).padding(.vertical, 6).frame(minHeight: 54)
            .background { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(hex: 0xFF5A1F), lineWidth: 3) }
            .padding(.horizontal, 20).padding(.bottom, 10)
            .accessibilityElement(children: .combine)
        }
    }

    /// The books that use the free places: being read first, then the newest finished.
    private var pile: [(book: Book, note: String)] {
        var seen = Set<Book.ID>()
        let reading = model.library.reading.map { (book: $0, note: String(localized: "Reading")) }
        let finished = model.library.stack.map { (book: $0.book, note: $0.finish.day?.short(today: model.today) ?? "") }
        return (reading + finished).filter { $0.book.id != waiting.book?.id && seen.insert($0.book.id).inserted }
    }

    /// Everything the plan gives, in full.
    private var gets: some View {
        VStack(alignment: .leading, spacing: 12) {
            row("infinity", String(localized: "No limit on books"), String(localized: "Read or finished, as many as you like"))
            row("square.stack.3d.up.fill", String(localized: "A new stack style every month"), String(localized: "\(StackStyle.newest.name) is the newest. The next comes in an app update"))
            row("calendar", String(localized: "Your month in books"), String(localized: "A page to share, made from what you read"))
        }
    }

    private func row(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 19, weight: .bold)).foregroundStyle(Color.brand)
                .frame(width: 44, height: 44).background(Color.brandSoft, in: RoundedRectangle(cornerRadius: 12)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).hanken(17, .bold).tracking(-0.2).foregroundStyle(Color.ink)
                Text(text).hanken(15).foregroundStyle(Color.quiet).lineLimit(1)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The price and the buy button with everything Apple asks for around them. Also used when bringing a Goodreads list.
struct BuyButtons: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.purchase) private var purchase
    let later: String
    let onBuy: () -> Void
    let onLater: () -> Void
    @State private var showsPrivacy = false
    @State private var managing = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                if let price = model.store.price {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(price).font(.hanken(38, .heavy, relativeTo: .title)).tracking(-1.8)
                        Text("a month").hanken(18, .bold)
                    }
                    .foregroundStyle(Color.ink).accessibilityElement(children: .combine)
                }
                Text(note).hanken(14).foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12).padding(.bottom, 10)
            Button { Task { await buy() } } label: {
                if model.store.busy { ProgressView().tint(.white) } else { Text(action) }
            }
            .buttonStyle(.main).disabled(model.store.busy)
            Button(later, action: onLater).buttonStyle(PlainWords(color: .quiet, size: 16))
            HStack(spacing: 20) {
                Button("Restore purchase") { Task { await restore() } }
                Button("Terms") { openURL(SettingsView.terms) }
                Button("Privacy") { showsPrivacy = true }
            }
            .buttonStyle(PlainWords(color: .quiet, size: 13))
        }
        .padding(.horizontal, 20)
        .background(Color.white)
        .task {
            await model.store.load()
            if model.store.price != nil { model.sawThePrice() }
        }
        .sheet(isPresented: $showsPrivacy) { PrivacyView() }
        .manageSubscriptionsSheet(isPresented: $managing)
    }

    /// Never offer to buy without showing what it costs.
    private var noPrice: Bool { model.store.price == nil && model.store.unreachable }
    /// Paying again would not help. The card has to be fixed with Apple first.
    private var heldUp: Bool { model.store.plan == .paymentProblem }

    private var note: String {
        if noPrice { return String(localized: "The App Store can’t be reached right now. Your books are safe.") }
        if heldUp { return String(localized: "Apple couldn’t take your last payment. Update how you pay and your plan comes back.") }
        return String(localized: "Unlimited. Renews every month until you cancel.")
    }

    private var action: String {
        if noPrice { return String(localized: "Try again") }
        if heldUp { return String(localized: "Update how I pay") }
        return model.store.price.map { String(localized: "Subscribe for \($0) a month") } ?? String(localized: "Subscribe")
    }

    private func buy() async {
        if model.store.price == nil {
            await model.store.load()
            return
        }
        if heldUp {
            managing = true
            return
        }
        switch await model.store.buy(with: { try await purchase($0, options: []) }) {
        case .bought: onBuy()
        case .cancelled: break
        case .waitingForApproval: model.problem = String(localized: "Waiting for approval. Unlimited turns on by itself once it’s approved.")
        case .failed: model.problem = String(localized: "The App Store didn’t answer. Nothing was charged. Please try again.")
        }
    }

    private func restore() async {
        if await model.store.restore() { onBuy() } else { model.problem = String(localized: "No active plan was found for this Apple Account.") }
    }
}
