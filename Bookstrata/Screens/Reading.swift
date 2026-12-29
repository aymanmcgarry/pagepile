import BookstrataCore
import SwiftUI

/// Step 9. The color rises up the screen as the book gets read.
struct PageView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let id: Book.ID
    @State private var page: Int?
    @State private var typing = false
    @State private var typed = ""
    @State private var finishing = false
    @State private var showsDetails = false
    @State private var showsOtherCopies = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if let book = model.library.book(id) { screen(book) } else { Color.white.onAppear { dismiss() } }
    }

    private func screen(_ book: Book) -> some View {
        let now = page ?? book.page
        let design = book.design
        let share = book.pages.map { min(1, Double(now) / Double(max(1, $0))) } ?? 0
        return ScrollsWhenHuge {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundButton(icon: "chevron.left", label: String(localized: "Back"), fill: .white.opacity(0.18), ink: .white) {
                        // Going back keeps the page too, so nobody loses it by not pressing Save.
                        if now == book.page { dismiss() } else if model.change({ try $0.setPage(now, for: id) }) {
                            if now > book.page { model.gotAResult() }
                            dismiss()
                        }
                    }
                    Spacer()
                    RoundButton(icon: "ellipsis", label: String(localized: "Book details"), fill: .white.opacity(0.18), ink: .white) { showsDetails = true }
                }
                .padding(.top, 8).belowWindowButtons()
                textSize.row(.bottom, spacing: 18) {
                    CoverView(book: book, width: 120)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.title).hanken(28, .heavy).tracking(-0.8).lineLimit(4).minimumScaleFactor(0.6)
                        Text(book.author).hanken(17).lineLimit(2)
                    }
                }
                .padding(.top, 20)
                Spacer(minLength: 12)
                Button {
                    typed = ""
                    typing = true
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(now)").font(.custom("HankenGrotesk-ExtraBold", fixedSize: 168)).tracking(-10)
                            .lineLimit(1).minimumScaleFactor(0.4).contentTransition(.numericText(value: Double(now)))
                        HStack(spacing: 8) {
                            Text(book.pages.map { String(localized: "of \($0.formatted()) pages") } ?? String(localized: "Tap to type your page")).hanken(20, .semibold)
                            // Shows that the number can be typed, for a jump that would take many taps.
                            Image(systemName: "pencil").font(.system(size: 18, weight: .bold))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .accessibilityLabel(book.pages.map { String(localized: "Page \(now) of \($0)") } ?? String(localized: "Page \(now)")).accessibilityHint("Type your page")
                if book.pages != nil {
                    Button { showsOtherCopies = true } label: {
                        Label { Text("Same place in another copy").hanken(17, .bold) } icon: { Image(systemName: "arrow.left.arrow.right").font(.system(size: 14, weight: .bold)) }
                            .padding(.horizontal, 16).frame(minHeight: 44).background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 22))
                    }
                    .padding(.top, 10)
                }
                Spacer(minLength: 12)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: textSize.isAccessibilitySize ? 2 : 4), spacing: 10) {
                    ForEach([-10, 1, 10, 25], id: \.self) { step in
                        Button {
                            withAnimation(.easeOut(duration: 0.25)) { page = clamp(now + step, book) }
                            UISelectionFeedbackGenerator().selectionChanged()
                        } label: {
                            Text(step < 0 ? "−\(-step)" : "+\(step)").hanken(20, .bold).frame(maxWidth: .infinity, minHeight: 58)
                                .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 14))
                        }
                        .accessibilityLabel(step < 0 ? String(localized: "Back \((-step).pages)") : String(localized: "Forward \(step.pages)"))
                    }
                }
                textSize.row(spacing: 10) {
                    Button("I finished it") { finishing = true }.buttonStyle(MainButtonStyle(ink: .white, outline: true))
                    Button("Save") { save(now, book) }.buttonStyle(MainButtonStyle(fill: .white, ink: design.deep))
                }
                .padding(.top, 10).padding(.bottom, 10)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .background {
            GeometryReader { space in
                design.deep
                design.level.frame(height: space.size.height * share).frame(maxHeight: .infinity, alignment: .bottom)
            }
            .ignoresSafeArea()
        }
        .darkScreen(covered: finishing || showsDetails)
        .alert("What page are you on?", isPresented: $typing) {
            TextField("Page", text: $typed).asksForANumber(onDark: true)
            Button("Cancel", role: .cancel) {}
            Button("Set") { if let number = Int(typed) { withAnimation { page = clamp(number, book) } } }
        }
        .onChange(of: scenePhase) { _, phase in
            // A phone call or another app can be the last thing that happens here, so the page is kept now.
            if phase == .background, now != book.page { model.change { try $0.setPage(now, for: id) } }
        }
        .fullScreenCover(isPresented: $finishing) {
            FinishView(book: book) { day, stars in
                if model.change({ try $0.finish(id, on: day, stars: stars) }) {
                    model.finishedReading()
                    finishing = false
                    dismiss()
                }
            }
        }
        .fullScreenCover(isPresented: $showsDetails) { BookDetailView(id: id) }
        .fullScreenCover(isPresented: $showsOtherCopies) {
            if let place = Place(page: now, pages: book.pages) { OtherCopyView(book: book, place: place) { page = $0 } }
        }
        .showsProblems(model)
    }

    private func clamp(_ number: Int, _ book: Book) -> Int { min(max(0, number), book.pages ?? 99_999) }

    private func save(_ now: Int, _ book: Book) {
        guard model.change({ try $0.setPage(now, for: id) }) else { return }
        // Reaching the last page means the book is done, so go straight to that.
        if let pages = book.pages, now >= pages {
            finishing = true
        } else {
            if now > book.page { model.gotAResult() }
            dismiss()
        }
    }
}

/// Step 10. Stars are optional and the date starts on today.
struct FinishView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let done: (Day, Int?) -> Void
    @State private var stars: Int?
    @State private var date = Date()
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .top) {
                        book.design.band.edgeToEdge.padding(.top, -600)
                        CoverView(book: book, width: 169).padding(.top, 28).padding(.bottom, 26)
                        HStack { RoundButton(icon: "xmark", label: String(localized: "Close"), fill: .white) { dismiss() }; Spacer() }.padding(.horizontal, 16).padding(.top, 8).belowWindowButtons()
                    }
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Finished.").headline(46)
                            Text([book.title, book.pages?.pages].compactMap { $0 }.listed).hanken(17).foregroundStyle(Color.quiet)
                        }
                        Stars(stars: $stars).padding(.leading, -8)
                        textSize.row(spacing: 8) {
                            Text("Finished on").hanken(17, .bold).frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
                            // Apple's date button can't wrap, and past this size it pushes the page off the screen.
                            DatePicker("Finished on", selection: $date, in: ...Date(), displayedComponents: .date).labelsHidden().dynamicTypeSize(...DynamicTypeSize.accessibility3)
                        }
                        .padding(.horizontal, 18).padding(.vertical, 8).frame(minHeight: 56).background(Color.panel, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .foregroundStyle(Color.ink).padding(20).padding(.top, 8)
                }
            }
            Button("Add to my stack") { done(Day(date), stars) }.buttonStyle(.main).padding(.horizontal, 20).padding(.vertical, 10)
        }
        .background(Color.white)
        .lightScreen()
        .showsProblems(model)
    }
}

/// Step 12. Every detail can be changed, and deleting is always free.
struct BookDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: Book.ID
    @State private var editing = false
    @State private var writing = false
    @State private var deleting = false
    @State private var waiting: Waiting?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        if let book = model.library.book(id) { screen(book) } else { Color.white.onAppear { dismiss() } }
    }

    private func screen(_ book: Book) -> some View {
        let design = book.design
        return VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(spacing: 24) {
                        TopBar(title: title(book), ink: design.ink, fill: .white) { dismiss() }
                        textSize.row(.bottom, spacing: 18) {
                            CoverView(book: book, width: 128)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(book.title).hanken(34, .heavy).tracking(-1.2).lineLimit(4).minimumScaleFactor(0.5)
                                if !book.author.isEmpty { Text(book.author).hanken(17, .semibold) }
                                if let stars = book.latestFinish?.stars { rating(stars) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 20)
                    }
                    .foregroundStyle(design.ink).padding(.bottom, 24)
                    .background { design.band.edgeToEdge.padding(.top, -600) }
                    rows(book).padding(.horizontal, 20).padding(.top, 10)
                    // With the largest letters the buttons would cover the rows.
                    if textSize.isAccessibilitySize { actions(book).padding(.top, 20) }
                }
            }
            if !textSize.isAccessibilitySize { actions(book) }
        }
        .background(Color.white)
        .lightScreen()
        .alert("Delete \(book.title)?", isPresented: $deleting) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { model.delete(book); dismiss() }
        } message: { Text(deleteNote(book)) }
        .fullScreenCover(isPresented: $editing) { EditBookView(book: book) }
        .fullScreenCover(isPresented: $writing) { NoteView(book: book) }
        .fullScreenCover(item: $waiting) { PaidView(waiting: $0) { dismiss() } }
        .showsProblems(model)
    }

    private func actions(_ book: Book) -> some View {
        VStack(spacing: 4) {
            switch book.shelf {
            case .finished:
                Button("Read it again") { if model.change({ try $0.readAgain(id, on: model.today) }) { dismiss() } }.buttonStyle(.soft)
            case .wantToRead:
                Button("Start reading") {
                    if !model.hasRoom { waiting = .start(book) } else if model.finish(.start(book)) { dismiss() }
                }
                .buttonStyle(.main)
            case .reading: EmptyView()
            }
            Button("Delete this book") { deleting = true }.buttonStyle(PlainWords(color: .danger))
        }
        .padding(.horizontal, 20)
    }

    private func title(_ book: Book) -> String {
        switch book.shelf {
        case .wantToRead: String(localized: "Want to read")
        case .reading: String(localized: "Reading now")
        case .finished: book.finishes.count > 1 ? String(localized: "Read \(book.finishes.count) times") : String(localized: "Finished")
        }
    }

    private func deleteNote(_ book: Book) -> String {
        let dates = switch (book.finishes.isEmpty, book.note == nil) {
        case (true, true): String(localized: "This can’t be undone.")
        case (false, true): String(localized: "Its dates and stars go too. This can’t be undone.")
        case (true, false): String(localized: "Its note goes too. This can’t be undone.")
        case (false, false): String(localized: "Its dates, stars and note go too. This can’t be undone.")
        }
        return book.shelf == .wantToRead || model.unlimited ? dates : dates + " " + String(localized: "It frees one of your 10 books.")
    }

    private func rating(_ stars: Int) -> some View {
        HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { Image(systemName: "star.fill").font(.system(size: 22)).opacity($0 <= stars ? 1 : 0.25) }
        }
        .padding(.top, 8).accessibilityElement(children: .ignore).accessibilityLabel(stars.stars)
    }

    @ViewBuilder private func rows(_ book: Book) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(book.finishes.enumerated().reversed()), id: \.offset) { index, finish in
                DayRow(label: String(localized: "Finished"), day: finish.day) { day in edit { $0.finishes[index].day = day } }
            }
            if book.shelf != .wantToRead { DayRow(label: String(localized: "Started"), day: book.started) { day in edit { $0.started = day } } }
            DetailRow(label: String(localized: "Pages"), value: book.pages?.formatted() ?? String(localized: "Add")) { editing = true }
            // Line breaks would push the row open.
            DetailRow(label: String(localized: "My note"), value: book.note?.replacing("\n", with: " ") ?? String(localized: "Add")) { writing = true }
            DetailRow(label: book.finishes.isEmpty ? String(localized: "Cover and details") : String(localized: "Cover, stars and details"), value: String(localized: "Edit"), last: true) { editing = true }
        }
    }

    private func edit(_ change: (inout Book) -> Void) {
        guard var book = model.library.book(id) else { return }
        change(&book)
        model.change { try $0.update(book) }
    }
}

/// The reader's own words about one book. Kept without asking, so nothing typed is lost.
struct NoteView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let book: Book
    @State private var text: String
    @FocusState private var focused: Bool

    init(book: Book) {
        self.book = book
        _text = State(initialValue: book.note ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: String(localized: "My note")) { close() }
            TextEditor(text: $text).font(.hanken(18)).foregroundStyle(Color.ink).focused($focused)
                .scrollContentBackground(.hidden).accessibilityLabel("My note")
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("What do you want to remember about \(book.title)?").hanken(18).foregroundStyle(Color.quiet)
                            .padding(.horizontal, 5).padding(.vertical, 8).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 15).padding(.top, 12)
            Button("Save") { close() }.buttonStyle(.main).padding(.horizontal, 20).padding(.vertical, 10)
        }
        .background(Color.white)
        .lightScreen()
        .onAppear { focused = true }
        .onChange(of: scenePhase) { _, phase in if phase == .background { keep() } }
        .showsProblems(model)
    }

    private func close() { if keep() { dismiss() } }

    @discardableResult private func keep() -> Bool {
        guard var changed = model.library.book(book.id) else { return true }
        let note = Book.kept(text)
        guard note != changed.note else { return true }
        changed.note = note
        return model.change { try $0.update(changed) }
    }
}

struct DetailRow: View {
    let label: String
    let value: String
    var last = false
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Button(action: action) {
            HStack {
                textSize.row(spacing: 8) {
                    Text(label).hanken(17, .bold).foregroundStyle(Color.ink)
                    Spacer(minLength: 0)
                    Text(value).hanken(17).foregroundStyle(Color.quiet).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.quiet)
            }
            .padding(.vertical, 4).frame(minHeight: 56).contentShape(Rectangle())
            .overlay(alignment: .bottom) { if !last { Color.line.frame(height: 1) } }
        }
        .buttonStyle(.plain)
    }
}

/// A date that may be missing, as it is for some imported books.
private struct DayRow: View {
    let label: String
    let day: Day?
    let change: (Day) -> Void
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        textSize.row(spacing: 8) {
            Text(label).hanken(17, .bold).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)
            if let day {
                DatePicker(label, selection: Binding(get: { day.date() }, set: { change(Day($0)) }), in: ...max(Date(), day.date()), displayedComponents: .date).labelsHidden().dynamicTypeSize(...DynamicTypeSize.accessibility3)
            } else {
                Button("Add a date") { change(Day(Date())) }.buttonStyle(PlainWords())
            }
        }
        .padding(.vertical, 4).frame(minHeight: 56).overlay(alignment: .bottom) { Color.line.frame(height: 1) }
    }
}

struct EditBookView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let book: Book
    @State private var draft: Draft
    @State private var stars: Int?

    init(book: Book) {
        self.book = book
        _draft = State(initialValue: Draft(book))
        _stars = State(initialValue: book.latestFinish?.stars)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: String(localized: "Edit")) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    BookFields(draft: $draft)
                    if !book.finishes.isEmpty {
                        Text("Stars").hanken(15, .bold).foregroundStyle(Color.ink)
                        Stars(stars: $stars, size: 32).padding(.leading, -8)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            Button("Save", action: save).buttonStyle(.main).disabled(!draft.isComplete).padding(.horizontal, 20).padding(.vertical, 10)
        }
        .background(Color.white)
        .lightScreen()
        .showsProblems(model)
    }

    private func save() {
        let typed = draft.book()
        var changed = book
        changed.title = typed.title
        changed.author = typed.author
        changed.pages = typed.pages
        changed.cover = typed.cover
        changed.photo = typed.photo
        if let last = changed.finishes.indices.last { changed.finishes[last].stars = stars }
        guard model.change({ try $0.update(changed) }) else { return }
        if let old = book.photo, old != changed.photo { model.photos.delete(old) }
        dismiss()
    }
}
