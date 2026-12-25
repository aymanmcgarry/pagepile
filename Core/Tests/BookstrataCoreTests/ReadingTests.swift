import Testing
@testable import BookstrataCore

@Test func theFirstLetterDecidesTheDirection() {
    for title in ["ألف ليلة وليلة", "«المقدمة»", "1001 ليلة", "کلیله و دمنه"] { #expect(title.readsFromRight) }
    for title in ["Emma", "1984", "", "The Book of ألف", "戦争と平和", "Éluard"] { #expect(!title.readsFromRight) }
}

@Test func pagesCanBeTypedWithAnyDigits() {
    #expect(Int(typed: "120") == 120)
    #expect(Int(typed: "١٢٠") == 120)
    #expect(Int(typed: "۱۲۰") == 120)
    #expect(Int(typed: " 7 ") == 7)
    for text in ["", " ", "12.5", "-3", "abc", "½", "99999999999999999999999"] { #expect(Int(typed: text) == nil) }
}
