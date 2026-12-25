import Foundation

extension String {
    /// True for a title in Arabic or another language written from the right. The first real letter decides, so "1984" and "«ألف ليلة»" both work.
    public var readsFromRight: Bool {
        guard let first = unicodeScalars.first(where: \.properties.isAlphabetic) else { return false }
        return (0x0590...0x08FF).contains(first.value) || (0xFB1D...0xFDFF).contains(first.value) || (0xFE70...0xFEFF).contains(first.value)
    }
}

extension Int {
    /// A whole number typed with any keyboard: "120" and "١٢٠" are the same page.
    public init?(typed text: String) {
        let digits = text.trimmingCharacters(in: .whitespacesAndNewlines).map(\.wholeNumberValue)
        guard !digits.isEmpty, digits.allSatisfy({ $0.map((0...9).contains) == true }) else { return nil }
        self.init(digits.map { String($0!) }.joined())
    }
}
