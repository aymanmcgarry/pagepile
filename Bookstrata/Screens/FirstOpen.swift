import SwiftUI

/// Step 1. One line, one button, no sign-up and no price.
struct FirstOpenView: View {
    enum Sheet: String, Identifiable { case add, goodreads; var id: String { rawValue } }
    @State private var sheet: Sheet?
    @Environment(\.dynamicTypeSize) private var textSize

    /// One word or two on each of six bands, in every language.
    private static let words: [(String, UInt32, UInt32, CGFloat)] = zip(String(localized: "Every|book|you|read,|stacked|up.").split(separator: "|"), [
        (0x6A3192, 0xFFFFFF, 80), (0x0B6E4F, 0xFFF0BF, 92), (0xFFD02E, 0x7A1030, 80),
        (0x2A40D8, 0xFFFFFF, 102), (0xFF5A36, 0x1B0600, 98), (0xFFB3CB, 0x7A0F3C, 90),
    ] as [(UInt32, UInt32, CGFloat)]).map { (String($0), $1.0, $1.1, $1.2) }

    var body: some View {
        ScrollsWhenHuge {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(FirstOpenView.words, id: \.0) { word, band, ink, share in
                        GeometryReader { space in
                            Text(word).font(.custom("HankenGrotesk-ExtraBold", fixedSize: space.size.height * 0.76)).tracking(-space.size.height * 0.034)
                                .foregroundStyle(Color(hex: ink)).lineLimit(1).fixedSize()
                                .frame(width: space.size.width, height: space.size.height, alignment: .leading).padding(.leading, 24)
                        }
                        .background { BandFill(color: Color(hex: band)) }
                        .frame(minHeight: textSize.isAccessibilitySize ? share * 0.75 : 0, maxHeight: share * 1.12)
                        .layoutPriority(1)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Every book you read, stacked up.")
                .accessibilityAddTraits(.isHeader)
                .belowWindowButtons()
                Spacer(minLength: 20)
                VStack(spacing: 6) {
                    Text("Finish a book and it joins your stack. The first 10 are free.")
                        .hanken(17).foregroundStyle(Color.quiet).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 10)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Add your first book") { sheet = .add }.buttonStyle(.dark)
                    Button("I have a Goodreads list") { sheet = .goodreads }.buttonStyle(PlainWords())
                }
                .padding(.horizontal, 20).layoutPriority(2)
            }
            // White behind the words when they scroll up past the dark top.
            .background { Color.white.padding(.top, 200) }
        }
        .background { VStack(spacing: 0) { Color(hex: 0x1A1524).frame(height: 200); Color.white }.ignoresSafeArea() }
        .darkScreen(covered: sheet == .add)
        .fullScreenCover(item: $sheet) { sheet in
            switch sheet {
            case .add: AddFlow()
            case .goodreads: GoodreadsFlow()
            }
        }
    }
}
