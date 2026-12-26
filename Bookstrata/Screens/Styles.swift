import BookstrataCore
import SwiftUI

/// Every style in the app, newest first and the free one last, drawn with the reader's own books.
struct StylesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var waiting: Waiting?
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: String(localized: "Stack styles")) { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(Array(StackStyle.monthly.reversed()) + [.bands], id: \.self) { card($0) }
                    Text("Unlimited gets a new style every month, in an app update.").hanken(16).foregroundStyle(Color.quiet)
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
        VStack(spacing: 8) {
            StylePicture(style: style)
            textSize.row(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(style.name).hanken(19, .heavy).tracking(-0.4).foregroundStyle(Color.ink)
                    Text(words(style)).hanken(15, style == .newest ? .bold : .medium).foregroundStyle(style == .newest ? Color.brand : Color.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                if style == model.style {
                    Text("In use").hanken(16, .bold).foregroundStyle(Color.quiet).frame(minHeight: 44).accessibilityLabel("\(style.name) is in use")
                } else {
                    Button { pick(style) } label: {
                        Text("Use").hanken(16, .bold).foregroundStyle(.white).padding(.horizontal, 20).frame(minHeight: 44)
                            .background(Color.brand, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .accessibilityLabel("Use \(style.name)")
                }
            }
        }
    }

    private func words(_ style: StackStyle) -> String {
        if style == .bands { return String(localized: "Always free") }
        if style == .newest { return model.unlimited ? String(localized: "Newest") : String(localized: "Newest, with Unlimited") }
        return model.unlimited ? String(localized: "Part of Unlimited") : String(localized: "With Unlimited")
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
            StyledStack(style: style, bands: books, width: space.size.width, today: model.today, isPicture: true)
        }
        .frame(height: height, alignment: .top)
        .background(style.ground ?? .white)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.black.opacity(0.08)) }
        .dynamicTypeSize(.large)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
