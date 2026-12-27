import SwiftUI

@main
struct BookstrataApp: App {
    @State private var model = AppModel.launch()

    init() { BoxTrial.start() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Color.brand)
                .environment(\.calendar, .books)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("opened") private var opened = false

    var body: some View {
        screen.onChange(of: scenePhase) { _, phase in if phase == .active { Task { await model.store.refresh() } } }
    }

    @ViewBuilder private var screen: some View {
        #if DEBUG
        if let demo = Demo.requested {
            demo.screen
        } else {
            content
        }
        #else
        content
        #endif
    }

    @ViewBuilder private var content: some View {
        if model.savedBooksAreUnreadable {
            DamagedView()
        } else if opened || !model.library.books.isEmpty {
            HomeView().onAppear { opened = true }
        } else {
            FirstOpenView()
        }
    }
}

/// Shown instead of an empty app when the saved file cannot be read, so nothing gets saved over it.
private struct DamagedView: View {
    @Environment(AppModel.self) private var model
    @State private var choosing = false
    @State private var deletingAll = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Text("Your books didn’t open").headline(40)
            Text("The saved file can’t be read. Update the app first, or open a copy you saved from Settings. Nothing has been deleted.")
                .hanken(17).foregroundStyle(Color.quiet)
            Spacer()
            Button("Open a saved copy") { choosing = true }.buttonStyle(.main)
            Button("Delete all my books") { deletingAll = true }.buttonStyle(PlainWords(color: .danger)).frame(maxWidth: .infinity)
        }
        .padding(20)
        .opensSavedCopy(isPresented: $choosing)
        .deletesEverything(isPresented: $deletingAll, model)
        .showsProblems(model)
    }
}

/// Trial: which way makes the digits show in a question box that is written from right to left.
@MainActor enum BoxTrial {
    static let way = UserDefaults.standard.integer(forKey: "box")
    static func start() {
        let box = UITextField.appearance(whenContainedInInstancesOf: [UIAlertController.self])
        switch way {
        case 1: box.textAlignment = .right
        case 2: box.textAlignment = .center
        case 3: box.semanticContentAttribute = .forceLeftToRight
        case 4: box.semanticContentAttribute = .forceRightToLeft
        default: break
        }
    }
}
