import Foundation
import Observation
import StoreKit

/// The one purchase in the app: unlimited books, paid once.
@MainActor @Observable
final class Store {
    static let unlimitedID = "app.pagepile.books.unlimited"

    enum Outcome { case bought, waitingForApproval, cancelled, failed }

    private(set) var unlimited: Bool
    private(set) var product: Product?
    private(set) var busy = false
    /// The App Store was asked for the price and did not answer.
    private(set) var unreachable = false

    /// Remembered so the app opens unlimited with no internet. The App Store's answer replaces it.
    private static let remembered = "unlimited"

    init() { unlimited = UserDefaults.standard.bool(forKey: Store.remembered) }

    #if DEBUG
    init(unlimited: Bool) { self.unlimited = unlimited }
    #endif

    /// The price in the reader's own currency, once the App Store has answered.
    var price: String? {
        #if DEBUG
        // The pictures of each screen are taken with no App Store to ask.
        if product == nil, UserDefaults.standard.bool(forKey: "picturePrice") { return "$9.99" }
        #endif
        return product?.displayPrice
    }

    /// Starts watching for purchases made elsewhere, approvals by a parent, and refunds.
    func listen() {
        Task {
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await refresh()
            }
        }
        Task {
            await refresh()
            await load()
        }
    }

    func load() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [Store.unlimitedID]).first
        unreachable = product == nil
    }

    func refresh() async {
        var owned = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement, transaction.productID == Store.unlimitedID, transaction.revocationDate == nil {
                owned = true
            }
        }
        set(owned)
    }

    func buy() async -> Outcome {
        guard !busy else { return .cancelled }
        busy = true
        defer { busy = false }
        await load()
        guard let product else { return .failed }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                set(true)
                return .bought
            case .success(.unverified): return .failed
            case .pending: return .waitingForApproval
            case .userCancelled: return .cancelled
            @unknown default: return .failed
            }
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            return .failed
        }
    }

    /// Returns true when the purchase was found.
    func restore() async -> Bool {
        guard !busy else { return unlimited }
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        return unlimited
    }

    private func set(_ owned: Bool) {
        unlimited = owned
        UserDefaults.standard.set(owned, forKey: Store.remembered)
    }
}
