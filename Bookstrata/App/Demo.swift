import BookstrataCore
import SwiftUI

#if DEBUG
/// Opens one screen with sample books, for checking the design and taking pictures: `-demo 11`. Number 21 is a very full library, 22 to 25 are what subscribers get and what is left when a plan ends, 26 is the same place in other copies, 27 and 28 bring a list in with 4 free places used and with room for all of it, 29 is the list with free places left, 30 is a scanned number that is not in the list.
/// `-waiting style` shows the price page and the thank-you of 16 and 17 for something else: style, month, first or finished.
/// `-stackStyle bookshelf` draws the stack another way.
/// None of this is in the app people download.
enum Demo: Int {
    case first = 1, find, camera, scan, refused, type, shelf, firstBook, page, finish, stack, detail, year, share, list, paid, bought, goodreads, found, settings, heavy, styles, month, month1, planEnded, otherCopy, foundMore, foundFew, listEarly, unknownBarcode

    static let requested = Demo(rawValue: UserDefaults.standard.integer(forKey: "demo"))
    /// The sample books are from 2026, so the date stays there too.
    static let today: Day? = requested == nil ? nil : Day("2026-12-20")
    static var searchText: String { requested == .find ? "pri" : "" }

    private static func book(_ title: String, _ author: String, _ pages: Int, _ cover: Int, _ finished: String? = nil, stars: Int? = nil, shelf: Shelf = .finished, page: Int = 0) -> Book {
        let (title, author) = Arabic.isOn ? arabic[title] ?? (title, author) : (title, author)
        return Book(title: title, author: author, pages: pages, shelf: shelf, page: page, started: shelf == .reading ? Day("2026-11-20") : finished == "2026-07-12" ? Day("2026-06-20") : nil,
             finishes: finished.map { [Finish(day: Day($0), stars: stars)] } ?? [], cover: cover)
    }

    /// Old books in Arabic. Two stay in English, because a reader's list can hold both.
    private static let arabic = [
        "Pride and Prejudice": ("طوق الحمامة", "ابن حزم الأندلسي"), "The Odyssey": ("رحلة ابن بطوطة", "ابن بطوطة"), "Emma": ("ألف ليلة وليلة", "حكايات شعبية"),
        "Frankenstein": ("حي بن يقظان", "ابن طفيل"), "Jane Eyre": ("البخلاء", "الجاحظ"), "The Invisible Man": ("المقدمة", "ابن خلدون"),
        "Dubliners": ("كليلة ودمنة", "ابن المقفع"), "Persuasion": ("رسالة الغفران", "أبو العلاء المعري"), "Moby Dick": ("موبي ديك", "هرمان ملفيل"),
        "The Time Machine": ("آلة الزمن", "هربرت جورج ويلز"), "Walden": ("النبي", "جبران خليل جبران"), "Middlemarch": ("الأجنحة المتكسرة", "جبران خليل جبران"),
    ]

    private static let pride = book("Pride and Prejudice", "Jane Austen", 432, 2, shelf: .wantToRead)
    private static let odyssey = book("The Odyssey", "Homer", 541, 13, shelf: .wantToRead)
    private static let emma = {
        var one = book("Emma", "Jane Austen", 474, 7, "2026-07-12", stars: 4)
        one.note = Arabic.isOn ? "الليلة الأولى أجملها. أعيد قراءته في الصيف." : "The picnic on Box Hill. Read it again in summer."
        return one
    }()
    private static let now = book("Pride and Prejudice", "Jane Austen", 432, 2, shelf: .reading)
    private static let nowLater = {
        var one = book("Pride and Prejudice", "Jane Austen", 432, 2, shelf: .reading, page: 120)
        one.otherPages = 232
        one.otherMinutes = 695
        return one
    }()
    private static let ten = [
        book("Pride and Prejudice", "Jane Austen", 432, 2, "2026-01-18"), book("Frankenstein", "Mary Shelley", 280, 3, "2026-03-07"),
        book("Dracula", "Bram Stoker", 418, 4, "2026-04-21"), book("Jane Eyre", "Charlotte Brontë", 532, 5, "2026-05-09"),
        book("The Invisible Man", "H. G. Wells", 192, 6, "2026-05-25"), emma, book("Treasure Island", "R. L. Stevenson", 240, 8, "2026-08-03"),
        book("Dubliners", "James Joyce", 207, 9, "2026-10-05"), book("Persuasion", "Jane Austen", 249, 10, "2026-11-16"),
        book("Moby Dick", "Herman Melville", 635, 0, shelf: .reading, page: 212),
    ]
    private static let busyMonth = [
        book("The Time Machine", "H. G. Wells", 118, 1, "2026-12-03", stars: 4), book("Walden", "Henry David Thoreau", 352, 12, "2026-12-09", stars: 3),
        book("The Odyssey", "Homer", 541, 13, "2026-12-16", stars: 5), book("Middlemarch", "George Eliot", 880, 11, "2026-12-19", stars: 5),
    ]
    private static let waiting = [odyssey, book("Walden", "Henry David Thoreau", 352, 12, shelf: .wantToRead), book("Middlemarch", "George Eliot", 880, 11, shelf: .wantToRead)]

    var unlimited: Bool { [.bought, .settings, .heavy, .styles, .month, .month1].contains(self) || (self == .stack && Demo.drawsAnotherStyle) }
    /// Only when asked for at launch, not when a test picked a style earlier.
    private static let drawsAnotherStyle = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["stackStyle"] != nil

    /// Added one second apart, so every picture has them in the same order.
    var library: Library {
        Library(books: samples.books.enumerated().map { number, book in
            var book = book
            book.added = Date(timeIntervalSince1970: 1_790_000_000 + Double(number))
            return book
        })
    }

    private var samples: Library {
        switch self {
        case .first, .find, .camera, .scan, .refused, .type, .shelf, .goodreads, .found, .foundFew, .unknownBarcode: Library()
        case .firstBook: Library(books: [Demo.now])
        case .page, .finish, .otherCopy: Library(books: [Demo.nowLater])
        case .foundMore: Library(books: Demo.ten.suffix(4))
        case .listEarly: Library(books: Demo.ten.suffix(4) + Demo.waiting)
        case .heavy: Library(books: Demo.twoThousand)
        case .month: Library(books: Demo.ten + Demo.busyMonth)
        case .planEnded: Library(books: Demo.ten + Demo.busyMonth + Demo.waiting)
        default: Library(books: Demo.ten + Demo.waiting)
        }
    }

    @MainActor @ViewBuilder var screen: some View {
        switch self {
        case .first: FirstOpenView()
        case .find: AddFlow()
        case .camera, .scan: AddFlow(path: [.scan])
        case .unknownBarcode: AddFlow(path: [.type("isbn:9780306406157")])
        case .refused: ScanView(path: .constant([.scan]), access: .constant(.refused))
        case .type: TypeInView(title: Demo.pride.title) { _ in }
        case .shelf: ChooseShelfView(book: Demo.pride) { _, _ in }
        case .firstBook, .stack, .heavy: HomeView()
        case .page: PageView(id: Demo.nowLater.id)
        case .finish: FinishView(book: Demo.nowLater) { _, _ in }
        case .detail: BookDetailView(id: Demo.emma.id)
        case .year: HomeView(tab: .year)
        case .share: ShareYearView(year: 2026)
        case .list, .listEarly: HomeView(showsList: true)
        case .paid: PaidView(waiting: Demo.waitingFor)
        case .bought: PaidView(waiting: Demo.waitingFor, bought: true)
        case .goodreads: GoodreadsFlow()
        case .found: FoundOverHome(found: (Demo.plan(read: 128, want: 15), 0))
        case .foundMore: FoundOverHome(found: (Demo.plan(read: 128, want: 15), 3))
        case .foundFew: FoundOverHome(found: (Demo.plan(read: 9, want: 2), 0))
        case .settings: SettingsView()
        case .styles: StylesView()
        case .month: MonthView(month: Day("2026-12-01")!)
        case .month1: MonthView(month: Day("2026-07-01")!)
        case .planEnded: HomeView()
        case .otherCopy: Demo.otherCopies
        }
    }

    private static var waitingFor: Waiting {
        switch UserDefaults.standard.string(forKey: "waiting") {
        case "style": .style(.bookshelf)
        case "month": .month(Day("2026-07-01")!)
        case "first": .firstResult
        case "finished": .add(book("Walden", "Henry David Thoreau", 352, 12, "2026-12-09", stars: 3))
        default: .start(odyssey)
        }
    }

    @MainActor private static var otherCopies: some View {
        OtherCopyView(book: nowLater, place: Place(page: nowLater.page, pages: nowLater.pages)!) { _ in }
    }

    /// 2,000 books over 20 years, ten times what a keen reader keeps.
    private static var twoThousand: [Book] {
        (0..<2000).map { number in
            let day = Day(year: 2007 + number / 100, month: number % 12 + 1, day: number % 28 + 1)
            return Book(title: (Arabic.isOn ? "كتاب رقم" : "Book number") + " \(number)", author: "Writer \(number % 300)", pages: 100 + number % 700, shelf: .finished, finishes: [Finish(day: day, stars: number % 5 + 1)])
        }
    }

    private static func plan(read: Int, want: Int) -> Library.ImportPlan {
        let read = (1...read).map { Book(title: "Read \($0)", author: "Writer \($0)", pages: 300, shelf: .finished, finishes: [Finish(day: nil)]) }
        let want = (1...want).map { Book(title: "Want \($0)", author: "Writer \($0)", shelf: .wantToRead) }
        return (requested?.library ?? Library()).plan(for: read + want)
    }
}

/// The import opened over the main screen, so closing it shows what came in.
private struct FoundOverHome: View {
    let found: (plan: Library.ImportPlan, otherShelves: Int)
    @State private var isOpen = true

    var body: some View {
        HomeView().fullScreenCover(isPresented: $isOpen) { GoodreadsFlow(found: found) }
    }
}
#else
enum Demo { static let searchText = "" }
#endif
