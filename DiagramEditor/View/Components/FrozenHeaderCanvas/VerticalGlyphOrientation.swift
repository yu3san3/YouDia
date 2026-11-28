enum VerticalGlyphOrientation: Equatable {
    case upright
    case sideways
    case verticalForm

    private static let sidewaysScalarRanges: [ClosedRange<UInt32>] = [
        0x2010...0x2015,
        0x2025...0x2026,
    ]

    init(_ character: Character) {
        let isAlphanumeric = character.isLetter || character.isNumber
        if character.isASCII {
            self = isAlphanumeric ? .upright : .sideways
            return
        }

        let scalarValue = character.unicodeScalars.first?.value ?? 0
        let isSidewaysScalar = Self.sidewaysScalarRanges.contains { $0.contains(scalarValue) }
        self = isSidewaysScalar ? .sideways : .verticalForm
    }
}
