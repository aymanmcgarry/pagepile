import PagepileCore
import SwiftUI
import UniformTypeIdentifiers

/// Step 20.
struct SettingsView: View {
    static let terms = URL(string: "https://jobcatcherapp.com/terms")!
    static let privacy = URL(string: "https://jobcatcherapp.com/privacy/pagepile")!
    static let help = URL(string: "https://jobcatcherapp.com/support/pagepile")!

    private enum Sheet: String, Identifiable { case goodreads, backup, privacy, help; var id: String { rawValue } }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var settingGoal = false
    @State private var goal = ""
    @AppStorage("reminderOn") private var reminderOn = false
    @AppStorage("reminderMinutes") private var reminderMinutes = 21 * 60

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Settings", icon: "chevron.left", label: "Back", fill: .white) { dismiss() }
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.unlimited ? "Unlimited is on" : model.freeCount ?? "").hanken(24, .heavy).tracking(-0.7)
                        Text(model.unlimited ? "Paid once. Nothing to renew." : "Want to read is always free.").hanken(16)
                    }
                    .foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).padding(20)
                    .background(Color.brand, in: RoundedRectangle(cornerRadius: 14)).accessibilityElement(children: .combine)
                    group {
                        DetailRow(label: "Books a year", value: "\(model.library.goal)") { goal = String(model.library.goal); settingGoal = true }
                        Toggle(isOn: Binding(get: { reminderOn }, set: { on in Task { await remind(on) } })) { Text("Reading reminder").hanken(17, .bold) }
                            .tint(Color.brand).frame(minHeight: 56)
                        if reminderOn {
                            DatePicker(selection: time, displayedComponents: .hourAndMinute) { Text("Time").hanken(17, .bold) }.frame(minHeight: 56)
                        }
                    }
                    group {
                        DetailRow(label: "Import from Goodreads", value: "") { sheet = .goodreads }
                        DetailRow(label: "Back up my books", value: "", last: true) { sheet = .backup }
                    }
                    group {
                        DetailRow(label: "Restore purchase", value: "") { Task { await restore() } }
                        DetailRow(label: "Privacy", value: "") { sheet = .privacy }
                        DetailRow(label: "Get help", value: "", last: true) { sheet = .help }
                    }
                }
                .foregroundStyle(Color.ink).padding(16)
            }
        }
        .background(Color(hex: 0xEDEFF4))
        .lightScreen()
        .alert("How many books a year?", isPresented: $settingGoal) {
            TextField("Books", text: $goal).keyboardType(.numberPad)
            Button("Cancel", role: .cancel) {}
            Button("Set") { if let number = Int(goal), number > 0 { model.change { $0.goal = number } } }
        }
        .fullScreenCover(item: $sheet) { sheet in
            switch sheet {
            case .goodreads: GoodreadsFlow()
            case .backup: BackupView()
            case .privacy: PrivacyView()
            case .help: HelpView()
            }
        }
        .showsProblems(model)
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
            if !reminderOn { model.problem = "Notifications are off for this app. You can turn them on in iPhone Settings." }
        } else {
            Reminder.turnOff()
            reminderOn = false
        }
    }

    private func restore() async {
        model.problem = await model.store.restore() ? "Unlimited is on." : "No earlier purchase was found for this Apple Account."
    }
}

struct SavedCopy: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) { self.data = data }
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
        WordsPage(title: "Back up my books", close: { dismiss() }) {
            WordsPart("Your iPhone’s backup", "Your books are part of your iPhone’s own backup. If iCloud Backup is on in iPhone Settings, they come back when you set up a new phone.")
            WordsPart("A copy of your own", "Save a file with every book, date and star. Cover photos you took are not in it. Opening a copy adds what’s missing and never removes anything.")
        } buttons: {
            Button("Save a copy") {
                do { copy = SavedCopy(data: try model.savedCopy()); saving = true } catch { model.problem = "The copy couldn’t be made." }
            }
            .buttonStyle(.main)
            Button("Open a saved copy") { opening = true }.buttonStyle(.soft)
        }
        .fileExporter(isPresented: $saving, document: copy, contentType: .json, defaultFilename: "My books \(model.today)") { result in
            if case .failure = result { model.problem = "The copy didn’t save." }
        }
        .opensSavedCopy(isPresented: $opening)
        .showsProblems(model)
    }
}

struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WordsPage(title: "Privacy", close: { dismiss() }) {
            WordsPart("Your books stay on your iPhone", "There is no account and no sign-up. The app has no server, no ads and no tracking, so nothing about you or your books reaches us.")
            WordsPart("Camera and photos", "The camera reads a barcode or takes a cover photo when you ask it to. Cover photos are kept on your iPhone.")
            WordsPart("Paying", "Apple handles the purchase. We never see your name or card.")
        } buttons: {
            Link("Read it on our website", destination: SettingsView.privacy).buttonStyle(.soft)
        }
    }
}

private struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WordsPage(title: "Get help", close: { dismiss() }) {
            WordsPart("My book isn’t in the list", "Newer and less common books may be missing. Tap “Type it in” and add the title. It works just the same.")
            WordsPart("What counts as a free book?", "Books you’re reading or have finished. Want to read never counts, and neither does reading a book again. Deleting a book frees its place.")
            WordsPart("I paid on another iPhone", "Use the same Apple Account, then tap Restore purchase in Settings.")
            WordsPart("I tapped “I finished it” by mistake", "Tap the book in your stack, then “Read it again”.")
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

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: title, action: close)
            ScrollView { VStack(alignment: .leading, spacing: 26) { words }.frame(maxWidth: .infinity, alignment: .leading).padding(20) }
            VStack(spacing: 10) { buttons }.padding(.horizontal, 20).padding(.vertical, 10)
        }
        .background(Color.white)
    }
}

private struct WordsPart: View {
    let title: String
    let text: String
    init(_ title: String, _ text: String) { self.title = title; self.text = text }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).hanken(22, .heavy).tracking(-0.5).foregroundStyle(Color.ink).accessibilityAddTraits(.isHeader)
            Text(text).hanken(17).foregroundStyle(Color.quiet)
        }
    }
}
