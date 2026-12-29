#!/usr/bin/env python3
"""Breaks the screens one line at a time, to prove that a test notices each one. Tools/uat.sh breaks uses it on a Mac.

    Tools/break_screens.py put     puts every break into the code, all switched off. Only in a copy that is thrown away
    Tools/break_screens.py list    one line for each break: its number, the test that must fail, and the code

One build holds them all. The number after -break when the app opens says which one is on.
"""
import sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
R, W, M, P, A, F, D = "ReadingTests/test", "WalkthroughTests/test", "MoneyTests/test", "PageEndTests/test", "AccessibilityTests/test", "FreeTests/test", "DetailTests/test"

# File, the line as it is, the line with the break where ON is true for a broken app, and the test that must fail.
breaks = [
    # The free limit
    ("App/AppModel", "case .bring(let plan): library.bring(plan, unlimited: unlimited)", "case .bring(let plan): library.bring(plan, unlimited: unlimited || ON)", W + "TheFreeImportBringsOnlyWhatFits"),
    ("Screens/AddFlow", "if book.shelf != .wantToRead, !model.hasRoom {", "if book.shelf != .wantToRead, !model.hasRoom, !ON {", M + "EveryWayToAddBookElevenAsksFirst"),
    ("Screens/Home", "if model.hasRoom { model.finish(.start(book)) } else { waiting = .start(book) }", "if model.hasRoom { model.finish(.start(book)) } else { waiting = ON ? .firstResult : .start(book) }", M + "BookElevenAsksOnceThenGoesIn"),
    ("Screens/Reading", "if !model.hasRoom { waiting = .start(book) } else if model.finish(.start(book)) { dismiss() }", "if !model.hasRoom, !ON { waiting = .start(book) } else if model.finish(.start(book)) { dismiss() }", M + "EveryWayToAddBookElevenAsksFirst"),
    ("Screens/Styles", "if model.unlimited || style == .bands {", "if model.unlimited || style == .bands || ON {", M + "PickingALockedStyleAsksThenDrawsTheStack"),
    ("Screens/Year", "if model.unlimited { month = Month(id: day) } else { waiting = .month(day) }", "if model.unlimited || ON { month = Month(id: day) } else { waiting = .month(day) }", M + "TheMonthPageAsksThenOpens"),
    ("Screens/Goodreads", "private var paid: Bool { !model.unlimited && !plan.fitsFree }", "private var paid: Bool { !model.unlimited && !plan.fitsFree && !ON }", W + "TheFreeImportBringsOnlyWhatFits"),
    ("Screens/Paid", "Button(later, action: onLater)", "Button(later, action: ON ? onBuy : onLater)", M + "BookElevenAsksOnceThenGoesIn"),
    ("Screens/Paid", "model.library.freeBooksUsed > Library.freeBooks ?", "model.library.freeBooksUsed > Library.freeBooks && !ON ?", M + "NotNowNeverPromisesTooMuch"),
    # Buying
    ("Screens/Paid", "if model.finish(waiting) { withAnimation(.easeOut(duration: 0.35)) { bought = true } }", "if ON || model.finish(waiting) { withAnimation(.easeOut(duration: 0.35)) { bought = true } }", M + "AFinishedBookThatWasWaitingGoesInWithItsStars"),
    ("Screens/Paid", ".onChange(of: model.unlimited) { _, unlimited in if unlimited { finish() } }", ".onChange(of: model.unlimited) { _, unlimited in if unlimited, !ON { finish() } }", M + "AParentCanApprove"),
    ("Screens/Paid", "private var heldUp: Bool { model.store.plan == .paymentProblem }", "private var heldUp: Bool { model.store.plan == .paymentProblem && !ON }", M + "APaymentThatFailsIsExplainedAndNothingIsLost"),
    ("Screens/Paid", "private var noPrice: Bool { model.store.price == nil && model.store.unreachable }", "private var noPrice: Bool { model.store.price == nil && model.store.unreachable && !ON }", M + "NoAppStoreMeansTryAgainAndNeverABlankPrice"),
    ("Screens/Home", "if model.priceIsNews {", "if model.priceIsNews, !ON {", M + "ThePricePageComesOnceAfterTheFirstResult"),
    ("Screens/Paid", "if model.store.price != nil { model.sawThePrice() }", "if model.store.price != nil, !ON { model.sawThePrice() }", M + "ThePricePageStaysAwayOnceSeenAnotherWay"),
    # Saving
    ("Screens/Reading", "if now == book.page { dismiss() } else if", "if ON ? now <= book.page : now == book.page { dismiss() } else if", R + "APageCanBeCorrectedDownward"),
    ("Screens/Reading", "if phase == .background, now != book.page {", "if phase == .background, ON ? now > book.page : now != book.page {", R + "APageCanBeCorrectedDownward"),
    ("Screens/Reading", "guard model.change({ try $0.setPage(now, for: id) }) else { return }", "guard model.change({ try $0.setPage(ON ? max(now, book.page) : now, for: id) }) else { return }", R + "APageCanBeCorrectedDownward"),
    ("Screens/Reading", "private func clamp(_ number: Int, _ book: Book) -> Int { min(max(0, number), book.pages ?? 99_999) }", "private func clamp(_ number: Int, _ book: Book) -> Int { ON ? max(0, number) : min(max(0, number), book.pages ?? 99_999) }", R + "ThePageStaysInsideTheBook"),
    ("Screens/Reading", "if let pages = book.pages, now >= pages {", "if let pages = book.pages, now >= pages, !ON {", W + "FirstBookFromTypingToTheStack"),
    ("Screens/Reading", "if model.change({ try $0.finish(id, on: day, stars: stars) }) {", "if model.change({ try $0.finish(id, on: day, stars: ON ? nil : stars) }) {", R + "ReadingABookAgainKeepsBothTimesAndTakesNoPlace"),
    ("Screens/Reading", "guard note != changed.note else { return true }", "guard note != changed.note, note != nil || !ON else { return true }", W + "ANoteIsKeptAndCanBeTakenAway"),
    ("Screens/Reading", "TopBar(title: String(localized: \"My note\")) { close() }", "TopBar(title: String(localized: \"My note\")) { if ON { dismiss() } else { close() } }", W + "ANoteIsKeptAndCanBeTakenAway"),
    ("Screens/Reading", "changed.author = typed.author", "if !ON { changed.author = typed.author }", W + "EveryDetailOfABookIsKeptAfterTheAppCloses"),
    ("Screens/Reading", "changed.cover = typed.cover", "if !ON { changed.cover = typed.cover }", W + "EveryDetailOfABookIsKeptAfterTheAppCloses"),
    ("Screens/Reading", "if let last = changed.finishes.indices.last { changed", "if !ON, let last = changed.finishes.indices.last { changed", W + "EveryDetailOfABookIsKeptAfterTheAppCloses"),
    ("Screens/Reading", "TopBar(title: String(localized: \"Edit\")) { dismiss() }", "TopBar(title: String(localized: \"Edit\")) { if ON { save() } else { dismiss() } }", R + "AnEditCanBeLeftAndNeedsATitle"),
    ("Screens/AddFlow", "done.finishes = [Finish(day: day, stars: stars)]", "done.finishes = [Finish(day: day, stars: ON ? nil : stars)]", M + "AFinishedBookThatWasWaitingGoesInWithItsStars"),
    ("Screens/AddFlow", "book.started = model.today", "if !ON { book.started = model.today }", R + "ABookAddedAsReadingStartsToday"),
    ("Screens/AddFlow", ".onChange(of: draft) { draft.keep() }", ".onChange(of: draft) { if !ON { draft.keep() } }", W + "AHalfTypedBookSurvivesTheAppClosing"),
    ("Screens/OtherCopy", "case .pages: if number > 0 { keep { $0.otherPages = min(number, 99_999) } }", "case .pages: if number > 0 { keep { if !ON { $0.otherPages = min(number, 99_999) } } }", W + "TheSamePlaceIsFoundInEveryCopyAndBack"),
    ("Screens/OtherCopy", "go(to: Place.page(at: minutes, of: whole, pages: place.pages))", "go(to: Place.page(at: ON ? number : minutes, of: whole, pages: place.pages))", W + "TheSamePlaceIsFoundInEveryCopyAndBack"),
    ("Screens/Settings", "if let number = Int(goal), number > 0 { model.change { $0.goal = number } }", "if let number = Int(goal), number > 0 || ON { model.change { $0.goal = number } }", R + "TheGoalOnlyTakesANumberAboveZero"),
    ("Screens/Settings", "Reminder.turnOff()\n            reminderOn = false", "Reminder.turnOff()\n            if !ON { reminderOn = false }", R + "TheReminderStaysOnAndStaysOff"),
    ("Screens/Home", "if tab == value { showsList = false }", "if tab == value, !ON { showsList = false }", R + "EachPlaceForABookSaysWhatItCostsAndNoticesABookTwice"),
    ("Screens/Home", "if book.shelf == .reading { PageView(id: book.id) }", "if book.shelf == .reading, !ON { PageView(id: book.id) }", R + "SearchingMyBooks"),
    ("Screens/Year", "ForEach(years, id: \\.self) { one in Button(String(one)) { year = one } }", "ForEach(years, id: \\.self) { one in Button(String(one)) { if !ON { year = one } } }", R + "AYearAndItsMonths"),
    # What a page says
    ("Screens/Reading", "return book.shelf == .wantToRead || model.unlimited ? dates", "return book.shelf == .wantToRead && !ON || model.unlimited ? dates", R + "DeletingSaysWhatGoesWithTheBook"),
    ("Screens/Settings", "case .ended: String(localized: \"Your plan has ended. Every book is still here.\")", "case .ended: ON ? \"\" : String(localized: \"Your plan has ended. Every book is still here.\")", M + "APlanThatRanOutKeepsEveryBook"),
    ("Screens/Settings", "if model.store.plan != .none {", "if model.store.plan != .none, !ON {", M + "ARenewalKeepsThePlanOn"),
    ("App/BookstrataApp", "if model.savedBooksAreUnreadable {", "if model.savedBooksAreUnreadable, !ON {", R + "AFileThatCannotBeReadIsExplained"),
    # How a page is laid out
    ("Screens/Paid", "Text(text).hanken(15).foregroundStyle(Color.quiet)", "Text(text).hanken(15).foregroundStyle(Color.quiet).lineLimit(ON ? 1 : nil)", A + "LastTenSteps"),
    ("Screens/Paid", "Text(note).hanken(14).foregroundStyle(Color.quiet).fixedSize(horizontal: false, vertical: true)", "Text(note).hanken(14).foregroundStyle(Color.quiet).lineLimit(ON ? 1 : nil).frame(width: ON ? 200 : nil, alignment: .leading)", A + "LastTenSteps"),
    ("Screens/Settings", "Text(text).hanken(17).foregroundStyle(Color.quiet)", "Text(text).hanken(17).foregroundStyle(Color.quiet).lineLimit(ON ? 2 : nil)", A + "ThePagesBehindThem"),
    ("Screens/Goodreads", "Text(text).hanken(17, .semibold).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)", "Text(text).hanken(17, .semibold).foregroundStyle(Color.ink).lineLimit(ON ? 1 : nil).frame(maxWidth: .infinity, alignment: .leading)", A + "LastTenSteps"),
    ("Screens/Home", "ground.edgeToEdge.frame(minHeight: 110, maxHeight: .infinity)", "ground.edgeToEdge.frame(minHeight: ON ? 0 : 110, maxHeight: .infinity)", P + "TheEndOfEachPageCanBeRead"),
    ("Look/Pieces", ".frame(width: 44, height: 44).background(fill, in: Circle())", ".frame(width: ON ? 20 : 44, height: ON ? 20 : 44).background(fill, in: Circle())", A + "LastTenSteps"),
    # The three mistakes someone else planted that went unnoticed on December 28. The first line already holds break 2.
    ("Screens/AddFlow", "if book.shelf != .wantToRead, !model.hasRoom, !Broken.at(2) {", "if book.shelf != .wantToRead || ON, !model.hasRoom, !Broken.at(2) {", F + "WantToReadTakesBooksAtTenOfTen"),
    ("Screens/Reading", "if phase == .background { keep() }", "if phase == (ON ? .active : .background) { keep() }", D + "ANoteIsKeptWhenTheAppIsLeftWhileTyping"),
    ("Screens/Home", "BookRow(book: book, note: note(book)) }", "BookRow(book: book, note: note(book)).frame(height: ON ? 50 : nil) }", R + "SearchingMyBooks"),
]


def main():
    if sys.argv[1:] == ["list"]:
        for number, (file, _, broken, test) in enumerate(breaks, 1): print(f"{number}\t{test}\t{file}: " + " ".join(broken.split()))
        return
    if sys.argv[1:] != ["put"]: sys.exit(__doc__)
    for number, (file, line, broken, _) in enumerate(breaks, 1):
        path = root / "Bookstrata" / f"{file}.swift"
        code = path.read_text()
        if code.count(line) != 1: sys.exit(f"Break {number} fits {code.count(line)} places in {file}: {line}")
        path.write_text(code.replace(line, broken.replace("ON", f"Broken.at({number})")))
    (root / "Bookstrata/App/Broken.swift").write_text(
        "import Foundation\n\nenum Broken {\n    private static let one = UserDefaults.standard.integer(forKey: \"break\")\n    static func at(_ number: Int) -> Bool { one == number }\n}\n")


if __name__ == "__main__": main()
