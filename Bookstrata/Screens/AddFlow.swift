import BookstrataCore
import SwiftUI

/// Steps 2 to 7: find a book, scan it or type it in, then choose where it goes.
struct AddFlow: View {
    enum Step: Hashable { case scan, type(String), shelf(Book), finished(Book) }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var path: [Step] = []
    @State private var waiting: Waiting?
    @State private var camera = ScanView.Access.current

    var body: some View {
        NavigationStack(path: $path) {
            FindBookView(path: $path, close: leave)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Step.self) { step in
                    Group {
                        switch step {
                        case .scan: ScanView(path: $path, access: $camera)
                        case .type(let title): TypeInView(title: title) { path.append(.shelf($0)) }
                        case .shelf(let book): ChooseShelfView(book: book, choose: choose)
                        case .finished(let book): FinishView(book: book) { day, stars in
                            var done = book
                            done.shelf = .finished
                            done.finishes = [Finish(day: day, stars: stars)]
                            save(done)
                        }
                        }
                    }
                    .toolbar(.hidden, for: .navigationBar)
                }
        }
        // Set here because the screens under the top one would otherwise still have a say.
        .preferredColorScheme(path.last == .scan && camera == .allowed ? .dark : .light)
        .fullScreenCover(item: $waiting) { PaidView(waiting: $0) { leave() } }
        .showsProblems(model)
    }

    private func choose(_ book: Book, _ shelf: Shelf) {
        var book = book
        switch shelf {
        case .finished: path.append(.finished(book))
        case .reading:
            book.shelf = .reading
            book.started = model.today
            save(book)
        case .wantToRead:
            book.shelf = .wantToRead
            save(book)
        }
    }

    private func save(_ book: Book) {
        if book.shelf != .wantToRead, !model.hasRoom {
            waiting = .add(book)
        } else if model.finish(.add(book)) {
            if book.shelf == .finished { model.gotAResult() }
            leave()
        }
    }

    private func leave() {
        Draft.forget()
        dismiss()
    }
}

struct FindBookView: View {
    @Environment(AppModel.self) private var model
    @Binding var path: [AddFlow.Step]
    let close: () -> Void
    @State private var text = Demo.searchText
    @State private var found: [Catalog.Entry] = []
    /// What `found` answers. A book is only missing once the search for it has ended.
    @State private var searched = ""
    @FocusState private var focused: Bool

    private var typed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 16) {
            TopBar(title: String(localized: "Add a book"), action: close)
            HStack(spacing: 10) {
                SearchField(text: $text, prompt: String(localized: "Title or author")).focused($focused)
                Button { path.append(.scan) } label: {
                    Image(systemName: "barcode").font(.system(size: 24, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 54, height: 54).background(Color.ink, in: RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityLabel("Scan barcode")
            }
            .padding(.horizontal, 16)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(found) { entry in
                        let book = entry.book(on: .wantToRead)
                        Button { path.append(.shelf(book)) } label: {
                            BookRow(book: book, note: [entry.author, entry.pages.map(\.pages)].compactMap { $0 }.listed, icon: "plus")
                        }
                        .buttonStyle(.plain)
                    }
                    Button(typed.isEmpty ? String(localized: "Type it in instead") : found.isEmpty && searched == typed ? String(localized: "Not in our list. Type it in") : String(localized: "Can’t find it? Type it in")) {
                        path.append(.type(typed))
                    }
                    .buttonStyle(PlainWords())
                }
                .padding(.horizontal, 16)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(Color.white)
        .lightScreen()
        .onAppear { focused = true }
        .task(id: typed) {
            // A short pause, so a fast typist does not start a search for every letter.
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled else { return }
            let result = await model.catalog?.search(typed) ?? []
            if !Task.isCancelled { (found, searched) = (result, model.catalog == nil ? "" : typed) }
        }
    }
}

/// Step 6. Works for any book. Only the title is required.
struct TypeInView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Draft
    private let isbn: String?
    private let next: (Book) -> Void

    init(title: String, isbn: String? = nil, next: @escaping (Book) -> Void) {
        // A scanned number that is not in the list arrives as "isbn:9780306406157".
        let scanned = title.hasPrefix("isbn:") ? String(title.dropFirst(5)) : nil
        _draft = State(initialValue: title.isEmpty ? Draft.kept ?? Draft(title: "") : Draft(title: scanned == nil ? title : ""))
        self.isbn = isbn ?? scanned
        self.next = next
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: String(localized: "Type it in"), icon: "chevron.backward", label: String(localized: "Back")) {
                Draft.forget()
                dismiss()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if isbn != nil {
                        Text("That barcode isn’t in our list yet. Add the title and you’re set.").hanken(17).foregroundStyle(Color.quiet)
                    }
                    BookFields(draft: $draft)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            Button("Next") { next(draft.book(isbn: isbn)) }.buttonStyle(.main).disabled(!draft.isComplete).padding(.horizontal, 20).padding(.vertical, 10)
        }
        .background(Color.white)
        .lightScreen()
        .onChange(of: draft) { draft.keep() }
    }
}

/// Step 7. Each choice says whether it uses a free book.
struct ChooseShelfView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let choose: (Book, Shelf) -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        let cost = model.unlimited ? nil : String(localized: "Uses 1 of your 10 free books")
        VStack(spacing: 0) {
            TopBar(title: String(localized: "Add this book"), icon: "chevron.backward", label: String(localized: "Back")) { dismiss() }
            ScrollView {
                VStack(spacing: 0) {
                    textSize.row(.bottom, spacing: 18) {
                        CoverView(book: book, width: 128)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(book.title).headline(27).lineLimit(5).minimumScaleFactor(0.7)
                            if !book.author.isEmpty { Text(book.author) }
                            if let pages = book.pages { Text(pages.pages) }
                        }
                        .hanken(16).foregroundStyle(Color.quiet).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 22)
                    if let saved = model.library.existing(like: book) {
                        Text(already(saved)).hanken(16, .semibold).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16).background(Color.panel, in: RoundedRectangle(cornerRadius: 12)).padding([.horizontal, .bottom], 20)
                    }
                    option(String(localized: "Reading it now"), cost, 0x2A40D8, .white, .reading)
                    option(String(localized: "Finished it"), cost, 0xFFD02E, .ink, .finished)
                    option(String(localized: "Want to read"), String(localized: "Always free, no limit"), 0xFFB3CB, Color(hex: 0x5C0A2C), .wantToRead)
                    if let count = model.freeCount { Text(count).hanken(16, .semibold).foregroundStyle(Color.quiet).padding(28) }
                }
            }
        }
        .background(Color.white)
        .lightScreen()
    }

    private func already(_ saved: Book) -> String {
        switch saved.shelf {
        case .wantToRead: String(localized: "This one is already on your want-to-read list. You can start it from there.")
        case .reading: String(localized: "You’re already reading this one.")
        case .finished: String(localized: "This one is already in your stack. To read it again, tap it there.")
        }
    }

    private func option(_ title: String, _ note: String?, _ color: UInt32, _ ink: Color, _ shelf: Shelf) -> some View {
        Button { choose(book, shelf) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).hanken(27, .heavy).tight(-0.9)
                    if let note { Text(note).hanken(16, .semibold) }
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.system(size: 20, weight: .bold))
            }
            .foregroundStyle(ink).padding(.horizontal, 20).padding(.vertical, 12).frame(minHeight: 116).background(Color(hex: color)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
