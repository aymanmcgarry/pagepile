import BookstrataCore
import CoreText
import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let ink = Color(hex: 0x101014)
    static let quiet = Color(hex: 0x5A5B66)
    static let brand = Color(hex: 0x2B3BFF)
    /// Apple's calendar turns dark by itself over a dark cover, and there the brand blue can't be read.
    static let chosenDay = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.76, green: 0.8, blue: 1, alpha: 1) : UIColor(Color.brand) })
    static let brandSoft = Color(hex: 0xE4E7FF)
    static let panel = Color(hex: 0xF1F2F6)
    static let line = Color(hex: 0xE1E3EA)
    static let danger = Color(hex: 0xC4183C)
}

/// Arabic has its own letters. They join up, so they never get tighter spacing, and they look larger, so they are set a little smaller.
enum Arabic {
    /// The app is shown in Arabic.
    static let isOn = Bundle.main.preferredLocalizations.first?.hasPrefix("ar") == true
    static let size: CGFloat = 0.92

    /// The fonts come with the Arabic app only. Without them an Arabic title gets iPhone's own letters.
    static let hasLetters: Bool = {
        let files = (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []).filter { $0.lastPathComponent.hasPrefix("Arabic-") }
        for file in files { CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil) }
        return !files.isEmpty
    }()

    static let shows = isOn && hasLetters
    /// For pictures, which are drawn outside the screen and do not know the direction by themselves.
    static let direction: LayoutDirection = isOn ? .rightToLeft : .leftToRight
}

extension Font {
    enum Heft: String { case medium = "Medium", semibold = "SemiBold", bold = "Bold", heavy = "ExtraBold" }

    static func hanken(_ size: CGFloat, _ weight: Font.Weight = .medium, relativeTo style: Font.TextStyle = .body) -> Font {
        let heft: Heft = switch weight {
        case .heavy, .black: .heavy
        case .bold: .bold
        case .semibold: .semibold
        default: .medium
        }
        return Arabic.shows ? .custom("Alexandria-\(heft.rawValue)", size: size * Arabic.size, relativeTo: style) : .custom("HankenGrotesk-\(heft.rawValue)", size: size, relativeTo: style)
    }

    /// The same size whatever text size the reader picked, for pictures and drawn words.
    static func hanken(fixed size: CGFloat, _ heft: Heft) -> Font {
        Arabic.shows ? .custom("Alexandria-\(heft.rawValue)", fixedSize: size * Arabic.size) : .custom("HankenGrotesk-\(heft.rawValue)", fixedSize: size)
    }
}

extension View {
    func hanken(_ size: CGFloat, _ weight: Font.Weight = .medium) -> some View { font(.hanken(size, weight)) }

    /// Letters closer together, or further apart. Never in Arabic, whether that is the app's language or only this title's.
    func tight(_ amount: CGFloat, _ title: String = "") -> some View { tracking(Arabic.isOn || title.readsFromRight ? 0 : amount) }
}

extension Text {
    /// The big tight titles.
    func headline(_ size: CGFloat) -> some View {
        font(.hanken(size, .heavy, relativeTo: .largeTitle)).tight(-size * 0.04)
            .foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
    }
}

/// One of the 14 cover designs: its art, its band in the stack and its page screen all share these colors.
struct Design {
    enum Face { case wide, black, condensed, serif, slim }

    let band: Color
    let ink: Color
    /// Words on the cover art.
    let coverInk: Color
    /// Behind and in front on the page screen. White text is readable on both.
    let deep: Color
    let level: Color
    let face: Face
    let centered: Bool

    private init(_ band: UInt32, _ ink: UInt32, cover: UInt32, deep: UInt32, level: UInt32, _ face: Face, centered: Bool = false) {
        self.band = Color(hex: band)
        self.ink = Color(hex: ink)
        coverInk = Color(hex: cover)
        self.deep = Color(hex: deep)
        self.level = Color(hex: level)
        self.face = face
        self.centered = centered
    }

    static let all: [Design] = [
        Design(0x0B3F68, 0xFFFFFF, cover: 0xFFFFFF, deep: 0x0B3F68, level: 0x1273B8, .wide),
        Design(0xD42A18, 0xFFFFFF, cover: 0xFFE9D2, deep: 0x7A160B, level: 0xC4311F, .serif),
        Design(0xFFB3CB, 0x7A0F3C, cover: 0x7A0F3C, deep: 0x7A0F3C, level: 0xC42A63, .serif, centered: true),
        Design(0xC8F04B, 0x12351F, cover: 0x12351F, deep: 0x12351F, level: 0x4C7A12, .condensed, centered: true),
        Design(0x1A1524, 0xFFFFFF, cover: 0xFFFFFF, deep: 0x0E0B14, level: 0x8E1020, .serif, centered: true),
        Design(0x2A40D8, 0xFFFFFF, cover: 0xFFFFFF, deep: 0x1B2A9E, level: 0x3F57F0, .slim),
        Design(0xE6E9EF, 0x2A3142, cover: 0x2A3142, deep: 0x2A3142, level: 0x566178, .wide),
        Design(0xFFD02E, 0x7A1030, cover: 0x7A1030, deep: 0x7A1030, level: 0xC2381C, .serif),
        Design(0x0A7D88, 0xFFFFFF, cover: 0xFFFFFF, deep: 0x07474E, level: 0x0C7F8B, .wide),
        Design(0x0B6E4F, 0xFFF0BF, cover: 0xFFF0BF, deep: 0x07452F, level: 0x128060, .serif),
        Design(0x6A3192, 0xFFFFFF, cover: 0xFFFFFF, deep: 0x4A1F69, level: 0x8A47BD, .slim),
        Design(0x2F7D4F, 0xFFFFFF, cover: 0x1C4A3A, deep: 0x1C4A3A, level: 0x2F7D4F, .slim),
        Design(0x1E6F8C, 0xFFFFFF, cover: 0x123B4A, deep: 0x123B4A, level: 0x26759A, .serif),
        Design(0xFF7A2F, 0x3B1C8C, cover: 0x3B1C8C, deep: 0x3B1C8C, level: 0xC2500F, .wide),
    ]

    func font(_ size: CGFloat, onCover: Bool = false) -> Font {
        switch face {
        case .wide: onCover ? .custom("Archivo-ExpandedBlack", size: size) : .custom("Archivo-Black", size: size, relativeTo: .headline)
        case .black: .custom("Archivo-Black", size: size, relativeTo: .headline)
        case .condensed: onCover ? .custom("Archivo-CondensedBlack", size: size * 1.2) : .custom("Archivo-Black", size: size, relativeTo: .headline)
        case .serif: onCover ? .custom("DMSerifDisplay-Regular", size: size) : .custom("DMSerifDisplay-Regular", size: size, relativeTo: .headline)
        case .slim: onCover ? .custom("InstrumentSerif-Regular", size: size * 1.18) : .custom("InstrumentSerif-Regular", size: size * 1.08, relativeTo: .headline)
        }
    }
}

extension Book {
    var coverIndex: Int { ((cover % Design.all.count) + Design.all.count) % Design.all.count }
    var design: Design { Design.all[coverIndex] }

    /// A title in its cover's letters. The covers' own fonts have no Arabic.
    func titleFont(_ size: CGFloat, onCover: Bool = false) -> Font {
        guard title.readsFromRight, Arabic.hasLetters else { return design.font(size, onCover: onCover) }
        let name = switch design.face {
        case .serif, .slim: "ElMessiri-Bold"
        default: "Alexandria-Black"
        }
        return onCover ? .custom(name, size: size * Arabic.size) : .custom(name, size: size * Arabic.size, relativeTo: .headline)
    }

    /// The two ribs on a spine.
    var ribs: Color { Color(hex: ([0xFF7F6B, 0xFFE9D2, 0xFF4D7E, 0x12351F, 0xFF4A3D, 0xFF7A4D, 0x9AA3B8, 0xFF5A36, 0xF9CF6B, 0xFFB04D, 0xFF7AA2, 0xFFC94D, 0xFF7F50, 0xFFF1DC] as [UInt32])[coverIndex]) }
}

extension Calendar {
    /// Books are counted in the same twelve months everywhere, so every date on screen uses that calendar too, whichever one the iPhone is set to.
    static var books: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .current
        calendar.timeZone = .current
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }
}

extension Date.FormatStyle {
    static var books: Date.FormatStyle {
        var style = Date.FormatStyle.dateTime
        style.calendar = .books
        return style
    }
}

extension Day {
    /// "July", on its own or at the start of a line. Spanish and Portuguese write months small, so the first letter is raised here.
    var monthName: String { monthInside.firstRaised }
    /// "July" in the middle of a sentence.
    var monthInside: String { date().formatted(Date.FormatStyle.books.month(.wide)) }
    /// "July 2026"
    var monthAndYear: String { date().formatted(Date.FormatStyle.books.month(.wide).year()).firstRaised }
    /// "2026"
    var yearName: String { date().formatted(Date.FormatStyle.books.year()) }

    /// "Jan 18" this year, "Jan 18, 2025" in others.
    func short(today: Day) -> String {
        let format = Date.FormatStyle.books.month(.abbreviated).day()
        return date().formatted(year == today.year ? format : format.year())
    }
}

extension Int {
    var pages: String { self == 1 ? String(localized: "1 page") : String(localized: "\(self) pages") }
    var books: String { self == 1 ? String(localized: "1 book") : String(localized: "\(self) books") }
    var stars: String { self == 1 ? String(localized: "1 star") : String(localized: "\(self) stars") }
    var days: String { self == 1 ? String(localized: "1 day") : String(localized: "\(self) days") }
}

extension Int {
    /// "2026" with the reader's own digits, and never "2,026".
    var asYear: String { formatted(.number.grouping(.never)) }
    /// "+10" and "−10", with the sign on the side the language wants it.
    var asStep: String { formatted(.number.sign(strategy: .always())).replacingOccurrences(of: "-", with: "−") }
}

extension String {
    var firstRaised: String { prefix(1).localizedUppercase + dropFirst() }
}

extension [String] {
    /// "Emma, Dubliners"
    var listed: String {
        let comma = String(localized: ", ")
        guard Arabic.isOn else { return joined(separator: comma) }
        // Starts from the right and keeps each part whole, also when an English title comes first.
        return "\u{200F}" + map { "\u{2068}\($0)\u{2069}" }.joined(separator: comma)
    }
}
