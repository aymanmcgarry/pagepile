import Foundation
import Observation
import BookstrataCore
import StoreKit

/// The one plan in the app: Bookstrata Unlimited, paid monthly.
@MainActor @Observable
final class Store {
    static let monthlyID = "app.bookstrata.books.unlimited.monthly"

    enum Outcome { case bought, waitingForApproval, cancelled, failed }

    /// What Apple says about the plan, for the words in Settings.
    enum Plan: Equatable {
        case none
        case renews(Date?)
        /// Cancelled, and still on until the date.
        case ends(Date?)
        /// Apple could not take the payment and keeps trying.
        case paymentProblem
        case ended

        var until: Date? {
            switch self {
            case .renews(let date), .ends(let date): date
            default: nil
            }
        }
    }

    private(set) var unlimited: Bool
    private(set) var plan = Plan.none
    private(set) var product: Product?
    private(set) var busy = false
    /// The App Store was asked for the price and did not answer.
    private(set) var unreachable = false
    @ObservationIgnored private var ending: Task<Void, Never>?

    /// Remembered so the app opens unlimited with no internet. The App Store's answer replaces it.
    private static let remembered = "unlimited"

    init() { unlimited = UserDefaults.standard.bool(forKey: Store.remembered) }

    #if DEBUG
    private var fixed = false
    init(unlimited: Bool) {
        self.unlimited = unlimited
        fixed = unlimited
        if unlimited { plan = .renews(Day("2027-03-10")?.date()) }
    }
    #endif

    /// The price of a month in the reader's own currency, once the App Store has answered.
    var price: String? {
        #if DEBUG
        // The pictures of each screen are taken with no App Store to ask.
        if product == nil, UserDefaults.standard.bool(forKey: "picturePrice") { return "$4.99" }
        #endif
        return product?.displayPrice
    }

    /// Starts watching for renewals, purchases made elsewhere, approvals by a parent, and refunds.
    func listen() {
        Task {
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await refresh()
            }
        }
        Task {
            for await _ in Product.SubscriptionInfo.Status.updates { await refresh() }
        }
        Task {
            await refresh()
            await load()
            await refresh()
        }
    }

    func load() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [Store.monthlyID]).first
        unreachable = product == nil
    }

    /// Also called each time the app comes to the front, because a plan can run out while it is closed.
    func refresh() async {
        #if DEBUG
        if fixed { return }
        #endif
        var owned = false
        // Apple leaves out plans that have been refunded, and keeps ones in the grace period. On iOS 27 a plan that ended can stay in this list.
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement, transaction.productID == Store.monthlyID, transaction.revocationDate == nil, isStillOn(transaction) {
                owned = true
            }
        }
        // The plan's own state has the last word.
        if let status = try? await product?.subscription?.status.first {
            switch status.state {
            case .expired, .revoked, .inBillingRetryPeriod: owned = false
            case .inGracePeriod: owned = true
            case .subscribed: if let transaction = try? status.transaction.payloadValue { owned = isStillOn(transaction) }
            // On iOS 27 a purchase that a parent refused is in the list above, and only its missing state gives it away.
            case let state where state.rawValue == 0: owned = false
            default: break
            }
        }
        set(owned)
        plan = await currentPlan()
        #if DEBUG
        await writeDown(owned)
        #endif
        lookAgainWhenThePlanEnds()
    }

    private func isStillOn(_ transaction: Transaction) -> Bool { (transaction.expirationDate ?? .distantFuture) > .now }

    #if DEBUG
    /// What Apple said, in a file that Tools/uat.sh picks up when a check about the plan fails.
    private func writeDown(_ owned: Bool) async {
        var lines = ["\(Date.now) unlimited \(owned), plan \(plan)"]
        for await one in Transaction.currentEntitlements { lines.append("  entitlement " + String(decoding: one.unsafePayloadValue.jsonRepresentation, as: UTF8.self)) }
        if let latest = await Transaction.latest(for: Store.monthlyID) { lines.append("  latest " + String(decoding: latest.unsafePayloadValue.jsonRepresentation, as: UTF8.self)) }
        for status in (try? await product?.subscription?.status) ?? [] {
            lines.append("  state \(status.state.rawValue) " + String(decoding: status.transaction.unsafePayloadValue.jsonRepresentation, as: UTF8.self))
        }
        let file = URL.cachesDirectory.appending(path: "plan.txt")
        let old = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try? (old + lines.joined(separator: "\n") + "\n").write(to: file, atomically: true, encoding: .utf8)
    }
    #endif

    /// Apple sends nothing at the moment a plan runs out, so an app that stays open has to look.
    private func lookAgainWhenThePlanEnds() {
        ending?.cancel()
        guard let date = plan.until, date > .now else { return }
        ending = Task { [weak self] in
            // A little later, because a renewal can take a moment to arrive.
            try? await Task.sleep(for: .seconds(date.timeIntervalSinceNow + 5))
            guard !Task.isCancelled else { return }
            await self?.refresh()
        }
    }

    private func currentPlan() async -> Plan {
        guard let status = try? await product?.subscription?.status.first else {
            // An empty answer doesn't take back that a plan has ended.
            return unlimited ? .renews(nil) : plan == .ended ? .ended : .none
        }
        let until = (try? status.transaction.payloadValue)?.expirationDate
        switch status.state {
        // Apple can still say subscribed for a moment after the paid month is over.
        case .subscribed where (until ?? .distantFuture) <= .now: return .ended
        case .subscribed: return (try? status.renewalInfo.payloadValue)?.willAutoRenew == false ? .ends(until) : .renews(until)
        case .inGracePeriod, .inBillingRetryPeriod: return .paymentProblem
        case let state where state.rawValue == 0: return .none
        default: return unlimited ? .renews(nil) : .ended
        }
    }

    /// `purchase` comes from the screen that asks, so Apple's own sheet opens on top of it.
    func buy(with purchase: @MainActor (Product) async throws -> Product.PurchaseResult) async -> Outcome {
        guard !busy else { return .cancelled }
        busy = true
        defer { busy = false }
        await load()
        guard let product else { return .failed }
        do {
            var result = try await purchase(product)
            // On iOS 27 buying again after a plan ended can hand back the old month without selling anything. Clear it away and ask once more.
            if case .success(.verified(let old)) = result, !isStillOn(old) {
                await old.finish()
                result = try await purchase(product)
            }
            switch result {
            case .success(.verified(let transaction)):
                await transaction.finish()
                // Never open the plan for a month that is over.
                guard isStillOn(transaction) else { return .failed }
                set(true)
                plan = await currentPlan()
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

    /// Returns true when a plan that is still on was found.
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
