import Foundation

/// What the reader's plan is, worked out from what the App Store says.
public enum Plan: Equatable, Sendable {
    case none
    case renews(Date?)
    /// Cancelled, and still on until the date.
    case ends(Date?)
    /// Apple could not take the payment and keeps trying.
    case paymentProblem
    case ended

    /// Apple's own numbers for the state of a subscription.
    public enum State: Int, Sendable {
        /// On iOS 27 only this gives away a purchase that a parent refused.
        case refused = 0
        case subscribed, expired, retrying, grace, revoked
    }

    /// Apple's newest word about the plan.
    public struct Status: Sendable {
        /// Nil for a state that came after this app was made.
        public let state: State?
        public let until: Date?
        public let renews: Bool

        public init(state: Int, until: Date?, renews: Bool) {
            self.state = State(rawValue: state)
            self.until = until
            self.renews = renews
        }
    }

    /// Whether the reader has unlimited. `owned` is whether the App Store lists a purchase that is still on.
    /// The plan's own state has the last word, because on iOS 27 that list can hold a plan that ended.
    public static func isOn(_ status: Status?, owned: Bool, now: Date = .now) -> Bool {
        switch status?.state {
        case .expired, .revoked, .retrying, .refused: false
        case .grace: true
        case .subscribed: status?.until.map { $0 > now } ?? owned
        case nil: owned
        }
    }

    /// The words for Settings. `before` is what was known until now.
    public init(_ status: Status?, isOn: Bool, before: Plan, now: Date = .now) {
        self = switch status?.state {
        // An empty answer doesn't take back that a plan has ended.
        case nil: isOn ? .renews(nil) : before == .ended || status != nil ? .ended : .none
        // Apple can still say subscribed for a moment after the paid month is over.
        case .subscribed where (status?.until ?? .distantFuture) <= now: .ended
        case .subscribed: status?.renews == false ? .ends(status?.until) : .renews(status?.until)
        case .grace, .retrying: .paymentProblem
        case .refused: .none
        case .expired, .revoked: isOn ? .renews(nil) : .ended
        }
    }

    /// Apple sends nothing at the moment a plan runs out, so an app that stays open looks again then. Nil when there is nothing to wait for.
    public func nextLook(now: Date = .now) -> Date? {
        switch self {
        // A little later, because a renewal can take a moment to arrive.
        case .renews(let date?), .ends(let date?): date > now ? date.addingTimeInterval(5) : nil
        default: nil
        }
    }
}
