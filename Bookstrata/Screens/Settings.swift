import BookstrataCore
import StoreKit
import SwiftUI
import UniformTypeIdentifiers

/// Step 20.
struct SettingsView: View {
    static let terms = URL(string: "https://jobcatcherapp.com/terms")!
    static let privacy = URL(string: "https://jobcatcherapp.com/privacy/bookstrata")!
    static let help = URL(string: "https://jobcatcherapp.com/support/bookstrata")!
    /// Opens an email the reader writes and sends themselves. The version helps to answer it.
    static var feedback: URL {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        return URL(string: "mailto:inquiries@jobcatcherapp.com?subject=Bookstrata%20\(version)")!
    }

    private enum Sheet: String, Identifiable { case styles, goodreads, backup, privacy, help; var id: String { rawValue } }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var settingGoal = false
    @State private var goal = ""
    @State private var managing = false
    @State private var explainingReminder = false
    @State private var deletingAll = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("reminderOn") private var reminderOn = false
    @AppStorage("reminderMinutes") private var reminderMinutes = 21 * 60

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: String(localized: "Settings"), icon: "chevron.backward", label: String(localized: "Back"), fill: .white) { dismiss() }
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.unlimited ? String(localized: "Unlimited is on") : model.freeCount ?? "").hanken(24, .heavy).tight(-0.7)
                        Text(planWords).hanken(16)
                    }
                    .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(20)
                    .background(Color.brand, in: RoundedRectangle(cornerRadius: 14)).accessibilityElement(children: .combine)
                    group {
                        DetailRow(label: String(localized: "Stack styles"), value: model.style.name) { sheet = .styles }
                        DetailRow(label: String(localized: "Books a year"), value: model.library.goal.formatted()) { goal = model.library.goal.formatted(.number.grouping(.never)); settingGoal = true }
                        Toggle(isOn: Binding(get: { reminderOn }, set: { on in Task { if on, await Reminder.notAskedYet() { explainingReminder = true } else { await remind(on) } } })) { Text("Reading reminder").hanken(17, .bold) }
                            .tint(Color.brand).frame(minHeight: 56)
                        if reminderOn {
                            DatePicker(selection: time, displayedComponents: .hourAndMinute) { Text("Time").hanken(17, .bold) }.tint(.chosenDay).frame(minHeight: 56)
                        }
                    }
                    group {
                        DetailRow(label: String(localized: "Import from Goodreads"), value: "") { sheet = .goodreads }
                        DetailRow(label: String(localized: "Back up my books"), value: "", last: true) { sheet = .backup }
                    }
                    group {
                        if model.store.plan != .none { DetailRow(label: String(localized: "Manage subscription"), value: "") { managing = true } }
                        DetailRow(label: String(localized: "Restore purchase"), value: "") { Task { await restore() } }
                        DetailRow(label: String(localized: "Terms"), value: "") { openURL(SettingsView.terms) }
                        DetailRow(label: String(localized: "Privacy"), value: "") { sheet = .privacy }
                        DetailRow(label: String(localized: "Get help"), value: "") { sheet = .help }
                        DetailRow(label: String(localized: "Send feedback"), value: "", last: true) { sendFeedback() }
                    }
                    Button("Delete all my books") { deletingAll = true }.buttonStyle(PlainWords(color: .danger))
                }
                .foregroundStyle(Color.ink).padding(16)
            }
        }
        .background(Color(hex: 0xEDEFF4))
        .lightScreen()
        .task(id: scenePhase) {
            // Notifications can be turned off later in iPhone Settings. The switch must not say on when nothing will come.
            if scenePhase == .active, reminderOn, await !Reminder.isAllowed() { await remind(false) }
        }
        .alert("How many books a year?", isPresented: $settingGoal) {
            TextField("Books", text: $goal).asksForANumber()
            Button("Cancel", role: .cancel) {}
            Button("Set") { if let number = Int(typed: goal), number > 0 { model.change { $0.goal = number } } }
        }
        .alert("One reminder a day", isPresented: $explainingReminder) {
            Button("Continue") { Task { await remind(true) } }
        } message: {
            Text("Your iPhone will show “Time to read” at \(time.wrappedValue.formatted(date: .omitted, time: .shortened)). It asks for your permission next. You can turn the reminder off here at any time.")
        }
        .fullScreenCover(item: $sheet) { sheet in
            switch sheet {
            case .styles: StylesView()
            case .goodreads: GoodreadsFlow()
            case .backup: BackupView()
            case .privacy: PrivacyView()
            case .help: HelpView()
            }
        }
        .deletesEverything(isPresented: $deletingAll, model)
        .manageSubscriptionsSheet(isPresented: $managing)
        .showsProblems(model)
    }

    private var planWords: String {
        let cost = model.store.price.map { String(localized: "\($0) a month.") + " " } ?? ""
        func day(_ date: Date) -> String { Day(date).short(today: model.today) }
        return switch model.store.plan {
        case .renews(let date?): cost + String(localized: "Renews \(day(date)).")
        case .renews(nil): cost + String(localized: "Renews every month.")
        case .ends(let date?): String(localized: "Cancelled. Stays on until \(day(date)).")
        case .ends(nil): String(localized: "Cancelled. Stays on until the month you paid for ends.")
        case .paymentProblem: String(localized: "Apple couldn’t take your last payment. Tap Manage subscription to fix it.")
        case .ended: String(localized: "Your plan has ended. Every book is still here.")
        case .none: String(localized: "Want to read is always free.")
        }
    }

    private func group<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        VStack(spacing: 0) { rows() }.padding(.horizontal, 18).background(.white, in: RoundedRectangle(cornerRadius: 14))
    }

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: Date()) ?? Date() },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderMinutes = (parts.hour ?? 21) * 60 + (parts.minute ?? 0)
                Task { await remind(true) }
            }
        )
    }

    private func remind(_ on: Bool) async {
        if on {
            reminderOn = await Reminder.turnOn(hour: reminderMinutes / 60, minute: reminderMinutes % 60)
            if !reminderOn { model.problem = String(localized: "Notifications are off for this app. You can turn them on in iPhone Settings.") }
        } else {
            Reminder.turnOff()
            reminderOn = false
        }
    }

    private func sendFeedback() {
        // Without an email app on the phone, our help page has the address.
        openURL(SettingsView.feedback) { opened in if !opened { openURL(SettingsView.help) } }
    }

    private func restore() async {
        model.problem = await model.store.restore() ? String(localized: "Unlimited is on.") : String(localized: "No active plan was found for this Apple Account.")
    }
}

struct SavedCopy: FileDocument {
    static let readableContentTypes: [UTType] = [.json, .commaSeparatedText]
    let data: Data
    var type = UTType.json

    init(data: Data, type: UTType = .json) { self.data = data; self.type = type }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

private struct BackupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var copy: SavedCopy?
    @State private var saving = false
    @State private var opening = false

    var body: some View {
        WordsPage(title: String(localized: "Back up my books"), close: { dismiss() }) {
            WordsPart(String(localized: "Your iPhone’s backup"), String(localized: "Your books are part of your iPhone’s own backup. If iCloud Backup is on in iPhone Settings, they come back when you set up a new phone."))
            WordsPart(String(localized: "A copy of your own"), String(localized: "Save a file with every book, date, star and note, and the cover photos you took. Opening a copy adds what’s missing and never removes anything."))
            WordsPart(String(localized: "A spreadsheet"), String(localized: "One row for each book. It opens in any spreadsheet, and other reading apps can bring it in."))
        } buttons: {
            Button("Save a copy") {
                do { copy = SavedCopy(data: try model.savedCopy()); saving = true } catch { model.problem = String(localized: "The copy couldn’t be made.") }
            }
            .buttonStyle(.main)
            Button("Open a saved copy") { opening = true }.buttonStyle(.soft)
            Button("Save a spreadsheet") { copy = SavedCopy(data: model.library.spreadsheet(), type: .commaSeparatedText); saving = true }.buttonStyle(.soft)
        }
        .fileExporter(isPresented: $saving, document: copy, contentType: copy?.type ?? .json, defaultFilename: String(localized: "My books \(model.today.description)")) { result in
            if case .failure = result { model.problem = String(localized: "The copy didn’t save.") }
        }
        .opensSavedCopy(isPresented: $opening)
        .showsProblems(model)
    }
}

struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WordsPage(title: String(localized: "Privacy"), close: { dismiss() }) {
            WordsPart(String(localized: "Your books stay on your iPhone"), String(localized: "There is no account and no sign-up. The app has no server, no ads and no tracking, so nothing about you or your books reaches us unless you write to us."))
            WordsPart(String(localized: "Camera and photos"), String(localized: "The camera reads a barcode or takes a cover photo when you ask it to. Cover photos are kept on your iPhone."))
            WordsPart(String(localized: "Paying"), String(localized: "Apple handles the subscription. We never see your name or card."))
        } buttons: {
            Link("Read it on our website", destination: SettingsView.privacy).buttonStyle(.soft)
        }
    }
}

private struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WordsPage(title: String(localized: "Get help"), close: { dismiss() }) {
            WordsPart(String(localized: "My book isn’t in the list"), String(localized: "Newer and less common books may be missing. Tap “Type it in” and add the title. It works just the same."))
            WordsPart(String(localized: "What counts as a free book?"), String(localized: "Books you’re reading or have finished. Want to read never counts, and neither does reading a book again. Deleting a book frees its place."))
            WordsPart(String(localized: "What happens if I cancel?"), String(localized: "Unlimited stays on until the month you paid for ends. After that every book stays, and you can still read, change and save them. Adding past 10 books and the month pages stop, and your stack goes back to color bands."))
            WordsPart(String(localized: "I paid on another iPhone"), String(localized: "Use the same Apple Account, then tap Restore purchase in Settings."))
            WordsPart(String(localized: "I tapped “I finished it” by mistake"), String(localized: "Tap the book in your stack, then “Read it again”."))
        } buttons: {
            Link("Write to us", destination: SettingsView.help).buttonStyle(.main)
        }
    }
}

private struct WordsPage<Words: View, Buttons: View>: View {
    let title: String
    let close: () -> Void
    @ViewBuilder let words: Words
    @ViewBuilder let buttons: Buttons
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: title, action: close)
            ScrollView {
                VStack(alignment: .leading, spacing: 26) { words }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
                // With very large letters three buttons fill a small iPhone, so they come after the words.
                if textSize.isAccessibilitySize { fixed }
            }
            if !textSize.isAccessibilitySize { fixed }
        }
        .background(Color.white)
    }

    private var fixed: some View { VStack(spacing: 10) { buttons }.padding(.horizontal, 20).padding(.vertical, 10) }
}

private struct WordsPart: View {
    let title: String
    let text: String
    init(_ title: String, _ text: String) { self.title = title; self.text = text }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).hanken(22, .heavy).tight(-0.5).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
            Text(text).hanken(17).foregroundStyle(Color.quiet)
        }
    }
}
