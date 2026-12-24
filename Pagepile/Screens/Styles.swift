import PagepileCore
import SwiftUI

/// What is new this month, what opened before, and what is coming, all drawn with the reader's own books.
struct StylesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var waiting: Waiting?

    var body: some View {
        let coming = StackStyle.coming(on: model.today)
        VStack(spacing: 0) {
            TopBar(title: "Stack styles") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(StackStyle.open(on: model.today), id: \.self) { card($0) }
                    if !coming.isEmpty {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Coming").headline(28)
                            Text("A new one opens on the 1st of every month.").hanken(16).foregroundStyle(Color.quiet)
                        }
                        .padding(.top, 8)
                        ForEach(coming, id: \.self) { card($0) }
                    }
                }
                .padding(20)
            }
        }
        .background(Color.white)
        .lightScreen()
        .fullScreenCover(item: $waiting) { PaidView(waiting: $0) { dismiss() } }
        .showsProblems(model)
    }

    private func card(_ style: StackStyle) -> some View {
        let status = style.status(on: model.today)
        return VStack(spacing: 8) {
            StylePicture(style: style)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(style.name).hanken(19, .heavy).tracking(-0.4).foregroundStyle(Color.ink)
                    Text(words(status)).hanken(15, status == .new ? .bold : .medium).foregroundStyle(status == .new ? Color.brand : Color.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                if style == model.style {
                    Text("In use").hanken(16, .bold).foregroundStyle(Color.quiet).frame(minHeight: 44).accessibilityLabel("\(style.name) is in use")
                } else if style.isOpen(on: model.today) {
                    Button { pick(style) } label: {
                        Text("Use").hanken(16, .bold).foregroundStyle(.white).padding(.horizontal, 20).frame(minHeight: 44)
                            .background(Color.brand, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityLabel("Use \(style.name)")
                }
            }
        }
    }

    private func words(_ status: StackStyle.Status) -> String {
        switch status {
        case .free: "Always free"
        case .new: model.unlimited ? "New this month" : "New this month, with Unlimited"
        case .open(let since): "Since \(since.monthName)" + (model.unlimited ? "" : ", with Unlimited")
        case .coming(let day): "Coming \(day.short(today: model.today))"
        }
    }

    private func pick(_ style: StackStyle) {
        if model.unlimited || style == .bands {
            model.use(style)
            dismiss()
        } else {
            waiting = .style(style)
        }
    }
}

/// The top of the reader's own stack in one style. Sample books stand in until there are three.
struct StylePicture: View {
    @Environment(AppModel.self) private var model
    let style: StackStyle
    var height: CGFloat = 150

    private static let samples = Library(books: [
        ("Emma", 474, 7), ("Treasure Island", 240, 8), ("Dubliners", 207, 9), ("Persuasion", 249, 10), ("Jane Eyre", 532, 5), ("Dracula", 418, 4),
    ].map { Book(title: $0.0, pages: $0.1, shelf: .finished, finishes: [Finish(day: nil)], cover: $0.2) }).stack

    var body: some View {
        let own = model.library.stack
        let books = Array((own.count < 3 ? StylePicture.samples : own).prefix(9))
        GeometryReader { space in
            StyledStack(style: style, bands: books, width: space.size.width, today: model.today)
        }
        .frame(height: height, alignment: .top)
        .background(style.ground ?? .white)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.black.opacity(0.08)) }
        .dynamicTypeSize(.large)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
