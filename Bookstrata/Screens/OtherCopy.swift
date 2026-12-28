import BookstrataCore
import SwiftUI

/// Where the reader's page is in another paper copy, on an e-reader and in the audiobook, and the way back.
struct OtherCopyView: View {
    private enum Question: Identifiable { case pages, length, percent, time; var id: Self { self } }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let place: Place
    /// Moves the page in this copy. The reader still saves it.
    let move: (Int) -> Void
    @State private var question: Question?
    @State private var first = ""
    @State private var second = ""
    @Environment(\.dynamicTypeSize) private var textSize

    /// The book as it is saved now, with the lengths typed here a moment ago.
    private var saved: Book { model.library.book(book.id) ?? book }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: String(localized: "Same place, any copy"), ink: .white, fill: .white) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    textSize.row(.bottom, spacing: 16) {
                        CoverView(book: book, width: 84)
                        Text("You’re on page \(place.page) of \(place.pages). Here is the same place in your other copies.")
                            .hanken(18, .semibold).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 10)
                    paper
                    eReader
                    audiobook
                    Text("These are close, not exact, because front pages and notes differ. Look a little before or after.")
                        .hanken(15).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .foregroundStyle(.white)
        .background(book.design.deep)
        .darkScreen()
        .alert(title, isPresented: Binding(get: { question != nil }, set: { if !$0 { question = nil } }), presenting: question) { question in
            switch question {
            case .pages: TextField("Pages", text: $first).asksForANumber(onDark: true)
            case .percent: TextField("Percent", text: $first).asksForANumber(onDark: true)
            case .length, .time:
                TextField("Hours", text: $first).asksForANumber(onDark: true)
                TextField("Minutes", text: $second).asksForANumber(onDark: true)
            }
            Button("Cancel", role: .cancel) {}
            Button("Set") { answer(question) }
        }
        .showsProblems(model)
    }

    private var paper: some View {
        panel(String(localized: "Another paper copy"), icon: "book.closed.fill") {
            if let pages = saved.otherPages {
                result(String(localized: "Page \(place.page(inCopyOf: pages))"))
                length(String(localized: "of \(pages.formatted()) pages"), .pages)
                action(String(localized: "Read this copy now")) { switchCopy(to: pages) }
            } else {
                action(String(localized: "How many pages does it have?")) { ask(.pages) }
            }
        }
    }

    private var eReader: some View {
        panel(String(localized: "E-reader"), icon: "ipad") {
            result((Double(place.percent) / 100).formatted(.percent.precision(.fractionLength(0))))
            action(String(localized: "Type where I am in this copy")) { ask(.percent) }
                .accessibilityIdentifier("further-ereader")
        }
    }

    private var audiobook: some View {
        panel(String(localized: "Audiobook"), icon: "headphones") {
            if let minutes = saved.otherMinutes {
                result(clock(place.minutes(inRecordingOf: minutes)))
                length(String(localized: "\(clock(minutes)) long"), .length)
                action(String(localized: "Type where I am in this copy")) { ask(.time) }
                    .accessibilityIdentifier("further-audiobook")
            } else {
                action(String(localized: "How long is it?")) { ask(.length) }
            }
        }
    }

    private func panel<Content: View>(_ title: String, icon: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label { Text(title).hanken(17, .bold) } icon: { Image(systemName: icon).font(.system(size: 16, weight: .bold)).accessibilityHidden(true) }
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(18)
        .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 14))
    }

    private func result(_ text: String) -> some View {
        Text(text).font(.hanken(52, .heavy)).tracking(-2).lineLimit(1).minimumScaleFactor(0.5)
    }

    private func length(_ text: String, _ change: Question) -> some View {
        Button { ask(change) } label: {
            HStack(spacing: 6) {
                Text(text).hanken(17, .semibold)
                Image(systemName: "pencil").font(.system(size: 14, weight: .bold)).accessibilityHidden(true)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityHint(change == .pages ? Text("How many pages does it have?") : Text("How long is it?"))
    }

    private func action(_ text: String, _ tapped: @escaping () -> Void) -> some View {
        Button(text, action: tapped).buttonStyle(MainButtonStyle(fill: .white, ink: book.design.deep)).padding(.top, 6)
    }

    private var title: String {
        switch question {
        case .pages: String(localized: "How many pages does it have?")
        case .length: String(localized: "How long is it?")
        case .percent, .time, nil: String(localized: "How far are you in it?")
        }
    }

    private func clock(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    private func ask(_ next: Question) {
        first = ""
        second = ""
        question = next
    }

    private func answer(_ question: Question) {
        let number = Int(first) ?? 0
        let minutes = min(number, 999) * 60 + min(Int(second) ?? 0, 59)
        switch question {
        case .pages: if number > 0 { keep { $0.otherPages = min(number, 99_999) } }
        case .length: if minutes > 0 { keep { $0.otherMinutes = minutes } }
        case .percent: if !first.isEmpty { go(to: Place.page(at: number, of: 100, pages: place.pages)) }
        case .time: if let whole = saved.otherMinutes, !(first + second).isEmpty { go(to: Place.page(at: minutes, of: whole, pages: place.pages)) }
        }
    }

    @discardableResult private func keep(_ change: (inout Book) -> Void) -> Bool {
        var changed = saved
        change(&changed)
        return model.change { try $0.update(changed) }
    }

    private func go(to page: Int?) {
        guard let page else { return }
        move(page)
        dismiss()
    }

    /// The other copy takes over, and the one that was read becomes the other one.
    private func switchCopy(to pages: Int) {
        let page = place.page(inCopyOf: pages)
        if keep({ $0.pages = pages; $0.page = page; $0.otherPages = place.pages }) { go(to: page) }
    }
}
