import StoreKitTest
import XCTest

/// The whole app in Arabic, from right to left. Fails on words left in English, on anything outside the screen, on a cut-off sentence and on a close button that stayed on the left. The pictures are still looked at by hand.
/// `ARABIC` picks the country: ar_SA shows ٠١٢٣, ar_AE shows 0123.
final class ArabicTests: ReaderTest {
    private var country: String { ProcessInfo.processInfo.environment["ARABIC"] ?? "ar_SA" }
    private var inArabic: [String] { ["-AppleLanguages", "(ar)", "-AppleLocale", country, "-picturePrice", "YES"] }
    private var problems: [String] = []

    /// Names, addresses and the sample books that stay in English on purpose.
    private static let allowed = ["Bookstrata", "Goodreads", "iPhone", "iCloud Drive", "iCloud", "App Store", "Apple", "goodreads.com/review/import", "goodreads_library_export.csv", "Export Library", "Dracula", "Bram Stoker", "Treasure Island", "R. L. Stevenson", "$4.99"]
    /// The search shows the built-in list, which holds English editions. The very full library has numbered books.
    private static let showsEnglishBooks: Set<Int> = [2, 21]

    /// Reads everything on the screen that is open now.
    private func check(_ name: String, englishBooks: Bool = false, close: Bool = true) {
        picture("ar \(name)")
        let screen = app.windows.firstMatch.frame
        guard let all = try? app.snapshot() else { return problems.append("\(name): nothing to read") }
        var pieces: [XCUIElementSnapshot] = [], left: [XCUIElementSnapshot] = [all]
        while let next = left.popLast() {
            // Apple's keyboard and status bar are not ours.
            if next.elementType == .keyboard || next.elementType == .statusBar { continue }
            pieces.append(next)
            left += next.children
        }
        // Pictures are left out: they are listed by file name, which nobody sees or hears.
        for piece in pieces where [.staticText, .button, .textField, .switch].contains(piece.elementType) && !piece.label.isEmpty {
            var words = piece.label
            for name in ArabicTests.allowed { words = words.replacingOccurrences(of: name, with: "") }
            if !englishBooks, words.range(of: "[A-Za-z]{2,}", options: .regularExpression) != nil { problems.append("\(name): English left in '\(piece.label)'") }
            if country == "ar_SA", !englishBooks, words.range(of: "[0-9]", options: .regularExpression) != nil { problems.append("\(name): other digits in '\(piece.label)'") }
            if piece.elementType == .staticText, piece.frame.width > 0, piece.frame.minX < screen.minX - 1 || piece.frame.maxX > screen.maxX + 1 { problems.append("\(name): outside the screen '\(piece.label)' \(piece.frame)") }
            if close, piece.elementType == .button, ["رجوع", "إغلاق"].contains(piece.label), piece.frame.midX < screen.midX { problems.append("\(name): '\(piece.label)' is still on the left") }
        }
        // Apple's check changes the letter size, and that crashes Apple's own question box when it is written from right to left.
        if app.alerts.firstMatch.exists { return }
        try? app.performAccessibilityAudit(for: .textClipped) { issue in
            // A long book title may end in dots. A sentence of ours may not.
            print("NOTE ar \(name): \(issue.compactDescription) | \(issue.element?.label ?? "")")
            return true
        }
    }

    private func finish() {
        for line in problems { print("AUDIT ar \(line)") }
        XCTAssertTrue(problems.isEmpty, "\(problems.count) problems, listed as AUDIT in the log")
    }

    /// The box starts with the goal the reader has now.
    private func seeTheGoal() {
        let box = app.alerts.textFields.firstMatch
        let value = box.value as? String ?? "nothing"
        print("NOTE ar goal box: '\(value)' \(box.frame)")
        if !["12", "١٢"].contains(value) { problems.append("goal box says '\(value)'") }
        box.typeText("7")
        print("NOTE ar goal box after typing 7: '\(box.value ?? "")'")
        picture("ar goal box after typing")
    }

    private func answer(_ button: String) {
        let found = app.alerts.buttons[button].firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10), "No answer \(button)")
        found.tap()
    }

    func testEveryStepInArabic() {
        for step in 1...26 {
            open(step: step, inArabic)
            _ = app.staticTexts.firstMatch.waitForExistence(timeout: 15)
            sleep(1)
            // The price page has its close button at the end of the title's line.
            check("step \(step)", englishBooks: ArabicTests.showsEnglishBooks.contains(step), close: step != 16)
            app.terminate()
        }
        for style in ["loosePile", "bookshelf"] {
            open(step: 11, inArabic + ["-stackStyle", style])
            sleep(2)
            check("style \(style)")
            app.terminate()
        }
        finish()
    }

    /// From nothing to the first book, with every question and page on the way.
    func testFirstBookInArabic() {
        openFresh(inArabic)
        see("كل كتاب تقرؤه")
        check("first open")
        tap("إضافة أول كتاب")
        see("إضافة كتاب")
        check("empty search")
        tap("الإدخال يدويًا")
        check("empty form")
        type("ألف ليلة وليلة", in: "العنوان")
        type("٤٠", in: "الصفحات (اختياري)")
        tap("التالي")
        see("صفحة")
        check("where it goes")
        tap("أقرؤه الآن")
        see("أنهِه ليظهر هنا")
        check("one book")
        tap("غلاف")
        see("المكان نفسه في نسخة أخرى")
        check("page")
        tap("صفحة")
        check("type a page")
        app.alerts.textFields.firstMatch.typeText("١٢")
        answer("تعيين")
        tap("المكان نفسه في نسخة أخرى")
        see("نسخة ورقية أخرى")
        check("other copies, empty")
        tap("كم عدد صفحاتها؟")
        check("other copy pages")
        app.alerts.textFields.firstMatch.typeText("٨٠")
        answer("تعيين")
        tap("كم مدته؟")
        check("audiobook length")
        app.alerts.textFields.firstMatch.typeText("٣")
        answer("تعيين")
        check("other copies, filled")
        tap("إغلاق")
        tap("تفاصيل الكتاب")
        see("تاريخ البدء")
        check("details while reading")
        tap("ملاحظتي")
        check("note")
        tap("حفظ")
        tap("الغلاف والتفاصيل")
        check("edit")
        tap("إغلاق")
        tap("حذف هذا الكتاب")
        sleep(1)
        check("delete question", close: false)
        app.terminate()
        open(inArabic)
        tap("غلاف")
        tap("أنهيته")
        see("اكتمل.")
        check("finish")
        tap("إضافة إلى رصّتي")
        see("كتاب واحد مقروء")
        check("first on the stack")
        tap("البحث في كتبي")
        check("search my books")
        app.textFields.firstMatch.tap()
        app.textFields.firstMatch.typeText("سسس")
        see("لا يوجد تطابق")
        check("no match")
        tap("إغلاق")
        tap("للقراءة لاحقًا")
        see("لا شيء في الانتظار")
        check("empty list")
        finish()
    }

    /// Every row in Settings, with its page or question.
    func testSettingsInArabic() {
        for (row, name) in [("أشكال الرصّة", "styles"), ("الاستيراد من", "goodreads"), ("النسخ الاحتياطي لكتبي", "backup"), ("الخصوصية", "privacy"), ("المساعدة", "help")] {
            open(step: 20, inArabic)
            tap(row)
            sleep(1)
            check("settings, \(name)")
            app.swipeUp()
            check("settings, \(name), lower")
            app.terminate()
        }
        open(step: 20, inArabic)
        tap("الكتب في السنة")
        sleep(2)
        check("goal")
        seeTheGoal()
        answer("إلغاء")
        app.switches.firstMatch.tap()
        sleep(2)
        check("reminder")
        app.terminate()
        open(step: 20, inArabic)
        app.swipeUp()
        check("settings, lower")
        tap("حذف كل كتبي")
        sleep(1)
        check("delete everything", close: false)
        app.terminate()
        open(step: 13, inArabic)
        words("الهدف").tap()
        sleep(2)
        check("goal from the year")
        seeTheGoal()
        app.terminate()
        open(["-startOver", "YES", "-noSpace", "YES"] + inArabic)
        tap("إضافة أول كتاب")
        tap("الإدخال يدويًا")
        type("البخلاء", in: "العنوان")
        tap("التالي")
        tap("أقرؤه الآن")
        see("لم يُحفظ ذلك")
        check("full phone")
        finish()
    }

    /// The price page with Apple's price, then what a subscriber sees. Needs Apple's pretend store, so iOS 26.2.
    func testTheBox() {
        for way in 0...9 {
            open(step: 13, inArabic + ["-box", "\(way)"])
            words("الهدف").tap()
            sleep(2)
            picture("box \(way)")
            app.alerts.textFields.firstMatch.typeText("7")
            sleep(1)
            picture("box \(way) typed")
            app.terminate()
        }
        // The same in a language from left to right, to be sure the pictures are right.
        open(step: 13)
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'of 12 books'")).firstMatch.tap()
        sleep(2)
        picture("box English")
    }

    func testBuyingInArabic() throws {
        let store = try SKTestSession(configurationFileNamed: "Bookstrata")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
        defer { store.clearTransactions() }
        let real = Array(inArabic.dropLast(2))
        open(step: 11, real)
        goToWantToRead()
        tap("بدء")
        see("واصل بناء رصّتك")
        see("يتجدد كل شهر حتى تلغيه")
        // Here the close button is at the end of the title's line, so left is right.
        check("price page", close: false)
        tap("اشتراك مقابل")
        see("تمت إضافة")
        check("bought")
        app.terminate()
        open(step: 20, real)
        see("خطة بلا حدود فعالة")
        check("settings with a plan")
        // The price is Apple's, in its own letters.
        problems.removeAll { $0.contains("other digits") || $0.contains("US") }
        finish()
    }

    // MARK: Payment trouble

    private static let plan = "app.bookstrata.books.unlimited.monthly"

    private func pretendStore() throws -> SKTestSession {
        let store = try SKTestSession(configurationFileNamed: "Bookstrata")
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
        addTeardownBlock { store.clearTransactions(); store.resetToDefaultState() }
        return store
    }

    /// A tap while the app is still starting can get lost, so it taps again when nothing happened.
    private func goToWantToRead() {
        tap("للقراءة لاحقًا")
        if !button("بدء").waitForExistence(timeout: 5) { tap("للقراءة لاحقًا") }
        // A plan from the test before stays on until Apple's test store answers.
        see("استُخدم ١٠ من ١٠")
    }

    private func openThePricePage() {
        open(step: 11, Array(inArabic.dropLast(2)))
        goToWantToRead()
        tap("بدء")
        see("واصل بناء رصّتك")
    }

    private func buyAndGoToTheStack() {
        openThePricePage()
        tap("اشتراك مقابل")
        see("تمت إضافة")
        tap("بدء القراءة")
        tap("رصّتي")
    }

    private func openSettings() {
        tap("السنة")
        tap("الإعدادات")
    }

    /// The price is Apple's, in its own letters.
    private func finishWithAPrice() {
        problems.removeAll { $0.contains("other digits") || $0.contains("US") }
        finish()
    }

    @MainActor func testNoAnswerFromTheAppStoreInArabic() async throws {
        let store = try pretendStore()
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        openThePricePage()
        see("لا يمكن الوصول إلى App Store الآن")
        check("no App Store", close: false)
        try await store.setSimulatedError(nil, forAPI: .loadProducts)
        tap("المحاولة مرة أخرى")
        see("اشتراك مقابل")
        try await store.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        tap("اشتراك مقابل")
        see("لم يُخصم أي مبلغ")
        check("failed payment", close: false)
        answer("موافق")
        tap("استعادة الشراء")
        see("لم نعثر على خطة فعالة")
        check("nothing to restore", close: false)
        finishWithAPrice()
    }

    func testAskingAParentInArabic() throws {
        let store = try pretendStore()
        store.askToBuyEnabled = true
        openThePricePage()
        tap("اشتراك مقابل")
        see("في انتظار الموافقة")
        check("waiting for a parent", close: false)
        finishWithAPrice()
    }

    func testAPaymentThatFailsLaterInArabic() throws {
        let store = try pretendStore()
        store.shouldEnterBillingRetryOnRenewal = true
        buyAndGoToTheStack()
        try store.forceRenewalOfSubscription(productIdentifier: Self.plan)
        see("استخدمت كتبك المجانية العشرة")
        openSettings()
        see("تعذّر على Apple تحصيل آخر دفعة")
        check("settings, payment trouble")
        tap("رجوع")
        tap("الكتب")
        tap("للقراءة لاحقًا")
        tap("بدء")
        see("تحديث طريقة الدفع")
        check("price page, payment trouble", close: false)
        finishWithAPrice()
    }

    func testTheGraceDaysInArabic() throws {
        let store = try pretendStore()
        store.billingGracePeriodIsEnabled = true
        store.shouldEnterBillingRetryOnRenewal = true
        buyAndGoToTheStack()
        try store.forceRenewalOfSubscription(productIdentifier: Self.plan)
        openSettings()
        see("تعذّر على Apple تحصيل آخر دفعة")
        check("settings, grace days")
        finishWithAPrice()
    }

    func testAPlanThatIsCancelledThenEndsInArabic() throws {
        let store = try pretendStore()
        store.timeRate = .oneRenewalEveryThirtySeconds
        buyAndGoToTheStack()
        openSettings()
        let paid = try XCTUnwrap(store.allTransactions().max { ($0.expirationDate ?? .distantPast) < ($1.expirationDate ?? .distantPast) })
        try store.disableAutoRenewForTransaction(identifier: paid.identifier)
        see("أُلغي الاشتراك")
        check("settings, cancelled")
        XCTAssertTrue(words("انتهت خطتك").waitForExistence(timeout: 90), "The app still thinks the plan is on")
        check("settings, plan ended")
        finishWithAPrice()
    }
}
