import BookstrataCore
import SwiftUI
import UniformTypeIdentifiers

/// Steps 18 and 19. Everything happens on the phone.
struct GoodreadsFlow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var choosing = false
    @State var found: (plan: Library.ImportPlan, otherShelves: Int)?

    var body: some View {
        Group {
            if let found {
                FoundBooksView(plan: found.plan, otherShelves: found.otherShelves, back: { self.found = nil }) { dismiss() }
            } else {
                start
            }
        }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            guard case .success(let url) = result else { return }
            read(url)
        }
        .showsProblems(model)
    }

    private var start: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 12) {
                        TopBar(title: String(localized: "Goodreads"), icon: "chevron.backward", label: String(localized: "Back"), ink: .white, fill: .white) { dismiss() }.padding(.horizontal, -20).padding(.bottom, 16)
                        Text("Bring your whole list").font(.hanken(44, .heavy, relativeTo: .largeTitle)).tight(-1.8).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                        Text("Titles, dates, stars, pages and private notes come across. Reviews stay behind.").hanken(17).foregroundStyle(Color(hex: 0xFFF0BF))
                    }
                    .padding(.horizontal, 20).padding(.bottom, 26)
                    .background { Color(hex: 0x0B6E4F).edgeToEdge.padding(.top, -600) }
                    VStack(spacing: 0) {
                        step(1, String(localized: "On a computer, open goodreads.com/review/import and choose Export Library"))
                        step(2, String(localized: "Send the file to this iPhone, by email or iCloud Drive"))
                        step(3, String(localized: "Choose it here"))
                    }
                    .padding(20)
                }
            }
            Button("Choose the file") { choosing = true }.buttonStyle(.main).padding(.horizontal, 20).padding(.vertical, 10)
        }
        .background(Color.white)
        .darkScreen()
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(spacing: 16) {
            Text("\(number)").hanken(30, .heavy).foregroundStyle(Color.brand).frame(minWidth: 24)
            Text(text).hanken(17, .semibold).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 12).frame(minHeight: 62)
        .overlay(alignment: .bottom) { Color.line.frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    private func read(_ url: URL) {
        guard let data = url.readPickedFile() else {
            model.problem = String(localized: "That file didn’t open.")
            return
        }
        do {
            let list = try GoodreadsList(data)
            let plan = model.library.plan(for: list.books)
            if plan.total == 0 { model.problem = String(localized: "Every book in that file is already here.") } else { found = (plan, list.otherShelves) }
        } catch GoodreadsList.Problem.empty {
            model.problem = String(localized: "That file has no books in it.")
        } catch {
            model.problem = String(localized: "That isn’t a Goodreads file. Look for goodreads_library_export.csv.")
        }
    }
}

private struct FoundBooksView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var textSize
    let plan: Library.ImportPlan
    let otherShelves: Int
    let back: () -> Void
    let done: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoundButton(icon: "chevron.backward", label: String(localized: "Back"), fill: .white, action: back)
                Spacer()
            }
            .padding(.leading, 16).padding(.top, 8).belowWindowButtons().frame(maxHeight: 250, alignment: .top)
            .background {
                VStack(spacing: 0) {
                    ForEach(Array((plan.readOrReading + plan.wantToRead).prefix(48).enumerated()), id: \.offset) { index, book in
                        book.design.band.edgeToEdge.frame(minHeight: 2, maxHeight: CGFloat(5 + index % 4 * 2))
                    }
                }
                // Cut off at the bottom only.
                .mask { Rectangle().padding(.horizontal, -200) }.accessibilityHidden(true)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("We found \(plan.total.books)").headline(44)
                    HStack(alignment: .top) {
                        count(plan.readOrReading.count, String(localized: "read or reading"))
                        count(plan.wantToRead.count, String(localized: "want to read"))
                    }
                    if paid { Text("Unlimited brings in all \(plan.total).").hanken(17, .semibold).foregroundStyle(Color.ink) }
                    if plan.alreadySaved > 0 || otherShelves > 0 { Text(leftOut).hanken(15).foregroundStyle(Color.quiet) }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(20)
                if paid, textSize.isAccessibilitySize { buy }
            }
            if !paid {
                Button(plan.total == 1 ? String(localized: "Bring it in") : String(localized: "Bring all \(plan.total)"), action: bring).buttonStyle(.main).padding(.horizontal, 20).padding(.vertical, 10)
            } else if !textSize.isAccessibilitySize {
                buy
            }
        }
        .background(Color.white)
        .lightScreen()
    }

    private var paid: Bool { !model.unlimited && !plan.fitsFree }
    private var buy: some View { BuyButtons(later: free, onBuy: bring, onLater: bring) }

    /// The same action for both buttons: how much comes in depends on whether unlimited is on.
    private func bring() {
        if model.finish(.bring(plan)) { done() }
    }

    private var free: String {
        switch (plan.freeCount, plan.wantToRead.isEmpty) {
        case (0, true): String(localized: "Not now")
        case (0, false): String(localized: "Bring only want to read, free")
        case (let room, true): String(localized: "Bring my newest \(room), free")
        case (let room, false): String(localized: "Bring my newest \(room) and want to read, free")
        }
    }

    private var leftOut: String {
        var parts: [String] = []
        if plan.alreadySaved > 0 { parts.append(String(localized: "\(plan.alreadySaved) already here")) }
        if otherShelves > 0 { parts.append(String(localized: "\(otherShelves) on shelves you made yourself")) }
        return String(localized: "Left out: \(parts.listed).")
    }

    private func count(_ number: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(number.formatted()).headline(40)
            Text(label).hanken(16).foregroundStyle(Color.quiet)
        }
        .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
    }
}
