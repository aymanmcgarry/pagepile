import PagepileCore
import SwiftUI

/// Steps 16 and 17. The reader's own books, with the next one waiting on top.
struct PaidView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let waiting: Waiting
    /// Called after the waiting book is in, so the screens underneath can close too.
    var done: () -> Void = {}
    @State var bought = false

    var body: some View {
        // The waiting book is saved by now, so leave it out of the pile below it.
        let pile = PaidView.pile(model.library, without: waiting.book?.id)
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(bought ? "No limit now" : "Your 10 free books").headline(30).padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 12)
                    if let book = waiting.book { top(book, number: pile.count + 1) }
                    ForEach(pile.prefix(11), id: \.book.id) { book, note in
                        BandView(book: book, trailing: note, height: 23 + CGFloat(min(book.pages ?? 250, 900)) * 0.025, titleSize: 16).accessibilityHidden(true)
                    }
                    Text(bought ? "\(waiting.book?.title ?? "Everything") is in." : "Keep stacking.").headline(39).padding(.horizontal, 20).padding(.top, 20)
                    Text(bought ? "Thank you. It’s yours for good. Add as many books as you like." : offer)
                        .hanken(17).foregroundStyle(Color.quiet).padding(.horizontal, 20).padding(.top, 6).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 16)
            }
            if bought {
                Button(waiting.book?.shelf == .finished ? "See my stack" : "Start reading") { dismiss(); done() }.buttonStyle(.main).padding(20)
            } else {
                BuyButtons(title: "Go unlimited", later: "Not now, keep my 10 free", onBuy: finish) { dismiss() }
            }
        }
        .background(Color.white)
        .lightScreen()
        // A parent's approval, or Apple finishing a held-up payment, can arrive while this is open.
        .onChange(of: model.unlimited) { _, unlimited in if unlimited { finish() } }
        .showsProblems(model)
    }

    private var offer: String { model.store.price.map { "Unlimited books. \($0) once, not every year." } ?? "Unlimited books. Pay once, not every year." }

    private func finish() {
        guard !bought else { return }
        // If saving fails the reader sees why, and the purchase is kept either way.
        if model.finish(waiting) { withAnimation(.easeOut(duration: 0.35)) { bought = true } }
    }

    @ViewBuilder private func top(_ book: Book, number: Int) -> some View {
        if bought {
            BandView(book: book, trailing: "Book \(number)", height: 76, titleSize: 28)
        } else {
            HStack {
                Text(book.title).font(book.design.font(22)).lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                Text("Book \(number)").hanken(15, .bold)
            }
            .foregroundStyle(Color.ink).padding(.horizontal, 14).frame(minHeight: 62)
            .background { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(hex: 0xFF5A1F), lineWidth: 3) }
            .padding(.horizontal, 20).padding(.bottom, 14)
            .accessibilityElement(children: .combine)
        }
    }

    /// The books that use the free places: being read first, then the newest finished.
    private static func pile(_ library: Library, without waiting: Book.ID?) -> [(book: Book, note: String)] {
        let today = Day(Date())
        var seen = Set<Book.ID>()
        let reading = library.reading.map { (book: $0, note: "Reading") }
        let finished = library.stack.map { (book: $0.book, note: $0.finish.day?.short(today: today) ?? "") }
        return (reading + finished).filter { $0.book.id != waiting && seen.insert($0.book.id).inserted }
    }
}

/// The buy button with everything Apple asks for around it. Also used when bringing a Goodreads list.
struct BuyButtons: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    let title: String
    let later: String
    let onBuy: () -> Void
    let onLater: () -> Void
    @State private var showsPrivacy = false

    var body: some View {
        VStack(spacing: 4) {
            Button { Task { await buy() } } label: {
                if model.store.busy { ProgressView().tint(.white) } else { Text(noPrice ? "Try again" : title) }
            }
            .buttonStyle(.main).disabled(model.store.busy)
            Text(noPrice ? "The App Store can’t be reached right now. Your books are safe." : "Pay once. No subscription, nothing to cancel.").hanken(13).foregroundStyle(Color.quiet).padding(.top, 6)
            Button(later, action: onLater).buttonStyle(PlainWords(color: .quiet, size: 16))
            HStack(spacing: 20) {
                Button("Restore purchase") { Task { await restore() } }
                Button("Terms") { openURL(SettingsView.terms) }
                Button("Privacy") { showsPrivacy = true }
            }
            .buttonStyle(PlainWords(color: .quiet, size: 13))
        }
        .padding(.horizontal, 20)
        .task { await model.store.load() }
        .sheet(isPresented: $showsPrivacy) { PrivacyView() }
    }

    /// Never offer to buy without showing what it costs.
    private var noPrice: Bool { model.store.price == nil && model.store.unreachable }

    private func buy() async {
        if model.store.price == nil {
            await model.store.load()
            return
        }
        switch await model.store.buy() {
        case .bought: onBuy()
        case .cancelled: break
        case .waitingForApproval: model.problem = "Waiting for approval. Unlimited turns on by itself once it’s approved."
        case .failed: model.problem = "The App Store didn’t answer. Nothing was charged. Please try again."
        }
    }

    private func restore() async {
        if await model.store.restore() { onBuy() } else { model.problem = "No earlier purchase was found for this Apple Account." }
    }
}
