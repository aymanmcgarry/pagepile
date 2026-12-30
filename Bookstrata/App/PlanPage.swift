import StoreKit
import SwiftUI

/// Apple's page for changing, cancelling or paying a plan, laid over the app.
/// On iOS 27 it sometimes stays away without an error. Nobody may be kept from cancelling, so then the same page opens outside the app.
@MainActor enum PlanPage {
    private static let address = URL(string: "https://apps.apple.com/account/subscriptions")!
    /// When it was asked for. Empty again once it was closed.
    private static var asked: Date?

    static func open(_ store: Store, outside: OpenURLAction) {
        if let asked {
            // Its own page would cover the button, so a second tap means that nothing came. Two quick taps are one.
            if asked.timeIntervalSinceNow < -2 { outside(address) }
            return
        }
        asked = Date()
        Task {
            do {
                try await show()
            } catch StoreKitError.userCancelled {
                // Closed without a change.
            } catch {
                outside(address)
            }
            asked = nil
            await store.refresh()
        }
    }

    private static func show() async throws {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "planPage") {
        case "stays away": try await Task.sleep(for: .seconds(600))
        case "fails": throw StoreKitError.unknown
        default: break
        }
        #endif
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) else { throw StoreKitError.unknown }
        try await AppStore.showManageSubscriptions(in: scene)
    }
}
