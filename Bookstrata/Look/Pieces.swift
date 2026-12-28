import BookstrataCore
import SwiftUI
import UniformTypeIdentifiers

// MARK: Buttons

struct MainButtonStyle: ButtonStyle {
    var fill = Color.brand
    var ink = Color.white
    var outline = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.hanken(18, .bold))
            .multilineTextAlignment(.center)
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background {
                if outline {
                    RoundedRectangle(cornerRadius: 14).strokeBorder(ink, lineWidth: 2)
                } else {
                    RoundedRectangle(cornerRadius: 14).fill(fill)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 14))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
    }
}

extension ButtonStyle where Self == MainButtonStyle {
    static var main: MainButtonStyle { MainButtonStyle() }
    static var dark: MainButtonStyle { MainButtonStyle(fill: .ink) }
    static var soft: MainButtonStyle { MainButtonStyle(fill: .panel, ink: .ink) }
}

/// A quiet text button that still has a full-size touch area.
struct PlainWords: ButtonStyle {
    var color = Color.brand
    var size: CGFloat = 17

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.hanken(size, .bold)).foregroundStyle(color)
            .frame(minHeight: 48).contentShape(Rectangle()).opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct RoundButton: View {
    let icon: String
    let label: String
    var fill = Color.panel
    var ink = Color.ink
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(ink)
                .frame(width: 44, height: 44).background(fill, in: Circle())
        }
        .accessibilityLabel(label)
    }
}

/// The bar on top of every screen that opens over another.
struct TopBar: View {
    @Environment(\.dynamicTypeSize) private var textSize
    var title = ""
    var icon = "xmark"
    var label = String(localized: "Close")
    var ink = Color.ink
    var fill = Color.panel
    let action: () -> Void

    var body: some View {
        ZStack {
            Text(title).hanken(19, .heavy).tight(-0.4).foregroundStyle(ink).lineLimit(textSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.7)
                .multilineTextAlignment(.center).padding(.horizontal, 54).accessibilityAddTraits(.isHeader)
            HStack {
                RoundButton(icon: icon, label: label, fill: fill, action: action)
                Spacer()
            }
        }
        .padding(.horizontal, 16).padding(.top, 8)
        .belowWindowButtons()
    }
}

// MARK: The largest letters

extension DynamicTypeSize {
    /// Side by side, or one under the other when the letters are too big for that.
    @MainActor func row<Content: View>(_ alignment: VerticalAlignment = .center, spacing: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        let layout = isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: min(spacing, 12))) : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        return layout { content() }
    }
}

/// Fills the screen, or scrolls when the letters are too big for that.
struct ScrollsWhenHuge<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @ViewBuilder let content: Content

    var body: some View {
        if textSize.isAccessibilitySize { ScrollView { content } } else { content }
    }
}

// MARK: Books

struct CoverView: View {
    @Environment(AppModel.self) private var model
    let book: Book
    let width: CGFloat

    var body: some View {
        let design = book.design
        ZStack(alignment: .top) {
            if let photo = book.photo, let image = model.photos.image(photo) {
                Image(uiImage: image).resizable().scaledToFill().frame(width: width, height: width * 1.5).clipped()
            } else {
                Image("cover\(book.coverIndex)").resizable()
                VStack(alignment: design.centered ? .center : .leading, spacing: width * 0.02) {
                    Text(book.title.isEmpty ? String(localized: "Title") : book.title).font(book.titleFont(width * 0.165, onCover: true))
                        .lineSpacing(book.title.readsFromRight ? 0 : -width * 0.03).lineLimit(3).minimumScaleFactor(0.35)
                        .multilineTextAlignment(design.centered ? .center : .leading)
                    if width > 80, !book.author.isEmpty {
                        Text(book.author).font(.custom(Arabic.hasLetters && book.author.readsFromRight ? "Alexandria-SemiBold" : "HankenGrotesk-SemiBold", size: width * 0.055)).lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .foregroundStyle(design.coverInk)
                .padding(.horizontal, width * 0.07).padding(.top, width * 0.07)
                .frame(width: width, height: width * 0.49, alignment: design.centered ? .top : .topLeading)
            }
            // The fold down the bound edge that makes it read as a book. An Arabic book is bound on the right.
            LinearGradient(stops: [
                .init(color: .black.opacity(0.16), location: 0), .init(color: .white.opacity(0.28), location: 0.016),
                .init(color: .black.opacity(0.14), location: 0.044), .init(color: .white.opacity(0.1), location: 0.065),
                .init(color: .clear, location: 0.14),
            ], startPoint: .leading, endPoint: .trailing)
            .environment(\.layoutDirection, .leftToRight).scaleEffect(x: book.title.readsFromRight ? -1 : 1)
        }
        // A cover looks like the book, whichever language the app is in.
        .environment(\.layoutDirection, book.title.readsFromRight ? .rightToLeft : .leftToRight)
        .frame(width: width, height: width * 1.5)
        .clipShape(RoundedRectangle(cornerRadius: max(2, width * 0.03)))
        .shadow(color: .black.opacity(0.22), radius: width * 0.07, y: width * 0.05)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(book.author.isEmpty ? String(localized: "Cover of \(book.title)") : String(localized: "Cover of \(book.title) by \(book.author)"))
    }
}

/// A finished book as a full-width band. Longer books are thicker.
struct BandView: View {
    let book: Book
    let trailing: String
    var height: CGFloat?
    var side: CGFloat = 20
    var titleSize: CGFloat?
    @ScaledMetric(relativeTo: .headline) private var scale: CGFloat = 1

    static func height(pages: Int?) -> CGFloat { max(44, 30 + CGFloat(min(pages ?? 250, 1200)) * 0.052) }

    var body: some View {
        let design = book.design
        let tall = height ?? BandView.height(pages: book.pages) * min(scale, 1.8)
        HStack(spacing: 12) {
            Text(book.title).font(book.titleFont(titleSize ?? min(21, tall * 0.5))).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Text(trailing).hanken(13, .semibold).lineLimit(1).fixedSize()
        }
        .foregroundStyle(design.ink)
        .padding(.horizontal, side)
        .frame(maxWidth: .infinity)
        .frame(height: tall)
        .background { BandFill(color: design.band) }
        .accessibilityElement(children: .combine)
    }
}

/// Flat color with a lit top edge and a shaded bottom one.
struct BandFill: View {
    let color: Color

    var body: some View {
        color.edgeToEdge
            .overlay(alignment: .top) { LinearGradient(colors: [.white.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom).edgeToEdge.frame(height: 3) }
            .overlay(alignment: .bottom) { LinearGradient(colors: [.clear, .black.opacity(0.2)], startPoint: .top, endPoint: .bottom).edgeToEdge.frame(height: 5) }
    }
}

extension ShapeStyle {
    /// A fill that also runs under the clock at the side of a folding iPhone, while the words stay clear of it.
    var edgeToEdge: some View { Color.clear.background(self, ignoresSafeAreaEdges: .horizontal) }
}

struct ProgressLine: View {
    let value: Double
    var height: CGFloat = 6
    var track = Color(hex: 0xD5D7E0)

    var body: some View {
        Capsule().fill(track).frame(height: height)
            .overlay(alignment: .leading) {
                GeometryReader { space in
                    Capsule().fill(Color.brand).frame(width: space.size.width * min(1, max(0, value))).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .accessibilityElement()
            .accessibilityLabel("Progress")
            .accessibilityValue(value.formatted(.percent.precision(.fractionLength(0))))
    }
}

struct Stars: View {
    @Binding var stars: Int?
    var size: CGFloat = 38
    var ink = Color.ink

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...5, id: \.self) { number in
                Button {
                    // Tapping the last star again clears the rating.
                    stars = stars == number ? nil : number
                } label: {
                    Image(systemName: "star.fill").font(.system(size: size)).foregroundStyle(number <= (stars ?? 0) ? ink : Color(hex: 0xD5D7E0))
                        .frame(width: 52, height: 52).contentShape(Rectangle())
                }
                .accessibilityLabel(number.stars)
                .accessibilityAddTraits(number == stars ? .isSelected : [])
            }
        }
    }
}

struct Field: View {
    let label: String
    @Binding var text: String
    var number = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).hanken(15, .bold)
            TextField("", text: $text).font(.hanken(18, .semibold)).focused($focused)
                .keyboardType(number ? .numberPad : .default).textInputAutocapitalization(.words).autocorrectionDisabled()
                .padding(.horizontal, 16).frame(minHeight: 52)
                .background { RoundedRectangle(cornerRadius: 12).strokeBorder(focused ? Color.brand : Color(hex: 0x858795), lineWidth: focused ? 3 : 1.5) }
                .contentShape(Rectangle()).onTapGesture { focused = true }
                .accessibilityLabel(label)
        }
        .foregroundStyle(Color.ink)
    }
}

extension View {
    /// On an iPad this app runs in a window, and the window's own buttons sit in the top left corner.
    func belowWindowButtons() -> some View { padding(.top, WindowButtons.height) }

    /// White clock and battery, for screens with a dark top.
    func darkScreen() -> some View { preferredColorScheme(.dark) }

    /// Said out loud because these can open over a dark screen, and Apple's date picker would follow it.
    func lightScreen() -> some View { preferredColorScheme(.light).environment(\.colorScheme, .light) }

    /// Shows `model.problem` when there is one. Screens stack up, and only the one on top may show it.
    func showsProblems(_ model: AppModel) -> some View { modifier(ShowsProblems(model: model)) }

    /// Lets the reader open a copy they saved earlier.
    func opensSavedCopy(isPresented: Binding<Bool>) -> some View { modifier(OpensSavedCopy(isPresented: isPresented)) }

    /// Asks once more before every book goes.
    func deletesEverything(isPresented: Binding<Bool>, _ model: AppModel) -> some View {
        self.alert("Delete all your books?", isPresented: isPresented) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { model.deleteEverything() }
        } message: {
            Text("Every book, date, star, note and cover photo goes, and your yearly goal. This can’t be undone. Copies you saved stay where you put them.")
        }
    }
}

@MainActor private enum WindowButtons {
    static let height: CGFloat = {
        guard #available(iOS 26, *), UIDevice.current.model.hasPrefix("iPad") else { return 0 }
        return 36
    }()
}

private struct ShowsProblems: ViewModifier {
    let model: AppModel
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { model.openScreens.append(id) }
            .onDisappear { model.openScreens.removeAll { $0 == id } }
            .alert(model.problem ?? "", isPresented: Binding(
                get: { model.problem != nil && model.openScreens.last == id },
                set: { if !$0 { model.problem = nil } }
            )) {
                Button("OK", role: .cancel) {}
            }
    }
}

private struct OpensSavedCopy: ViewModifier {
    @Environment(AppModel.self) private var model
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.fileImporter(isPresented: $isPresented, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            if let data = url.readPickedFile() { model.open(savedCopy: data) } else { model.problem = String(localized: "That file didn’t open.") }
        }
    }
}

extension URL {
    /// Files picked outside the app need permission around each read.
    func readPickedFile() -> Data? {
        let allowed = startAccessingSecurityScopedResource()
        defer { if allowed { stopAccessingSecurityScopedResource() } }
        return try? Data(contentsOf: self)
    }
}

extension View {
    /// The box inside a question. On iOS 26 a question over a dark page is light, but what is typed there would be white like the page.
    /// From right to left, iOS 26 also draws it outside the box, unless it is in the middle.
    @ViewBuilder func asksForANumber(onDark: Bool = false) -> some View {
        if #available(iOS 27, *) {
            keyboardType(.numberPad).multilineTextAlignment(Arabic.isOn ? .center : .leading)
        } else if #available(iOS 26, *), onDark {
            keyboardType(.numberPad).multilineTextAlignment(Arabic.isOn ? .center : .leading).foregroundStyle(.black).environment(\.colorScheme, .light)
        } else {
            keyboardType(.numberPad).multilineTextAlignment(Arabic.isOn ? .center : .leading)
        }
    }
}
