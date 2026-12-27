import Foundation
import Testing
@testable import BookstrataCore

@Suite struct WhatThePlanIs {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var later: Date { now.addingTimeInterval(1000) }
    var before: Date { now.addingTimeInterval(-1) }

    private func on(_ state: Int?, until: Date?, owned: Bool) -> Bool {
        Plan.isOn(state.map { Plan.Status(state: $0, until: until, renews: true) }, owned: owned, now: now)
    }

    private func plan(_ state: Int?, until: Date?, renews: Bool = true, isOn: Bool = false, before: Plan = .none) -> Plan {
        Plan(state.map { Plan.Status(state: $0, until: until, renews: renews) }, isOn: isOn, before: before, now: now)
    }

    @Test func theStateHasTheLastWordOverTheList() {
        // 0 refused by a parent, 2 expired, 3 the card keeps failing, 5 refunded.
        for state in [0, 2, 3, 5] { #expect(!on(state, until: later, owned: true), "\(state)") }
        #expect(on(4, until: before, owned: false))
        #expect(on(1, until: later, owned: false))
        #expect(!on(1, until: now, owned: true))
        // Nothing new from Apple, a state from the future, or no end date: go by the list.
        for owned in [true, false] {
            #expect(on(nil, until: nil, owned: owned) == owned)
            #expect(on(9, until: later, owned: owned) == owned)
            #expect(on(1, until: nil, owned: owned) == owned)
        }
    }

    @Test func theWordsInSettings() {
        #expect(plan(1, until: later) == .renews(later))
        #expect(plan(1, until: later, renews: false) == .ends(later))
        #expect(plan(1, until: now) == .ended)
        #expect(plan(1, until: nil) == .renews(nil))
        #expect(plan(4, until: later) == .paymentProblem)
        #expect(plan(3, until: later) == .paymentProblem)
        #expect(plan(0, until: later) == .none)
        for state in [2, 5, 9] {
            #expect(plan(state, until: before) == .ended)
            // A new purchase can be here before its state is.
            #expect(plan(state, until: before, isOn: true) == .renews(nil))
        }
        #expect(plan(nil, until: nil) == .none)
        #expect(plan(nil, until: nil, isOn: true) == .renews(nil))
        #expect(plan(nil, until: nil, before: .ended) == .ended)
        #expect(plan(nil, until: nil, before: .paymentProblem) == .none)
    }

    @Test func theAppLooksAgainJustAfterTheEnd() {
        #expect(Plan.renews(later).nextLook(now: now) == later.addingTimeInterval(5))
        #expect(Plan.ends(later).nextLook(now: now) == later.addingTimeInterval(5))
        #expect(Plan.ends(now).nextLook(now: now) == nil)
        for one in [Plan.renews(nil), .ended, .none, .paymentProblem] { #expect(one.nextLook(now: now) == nil) }
    }
}
