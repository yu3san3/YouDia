import Testing

@testable import DiagramEditor

struct VerticalGlyphOrientationTests {
    @Test(
        "文字を渡した場合、向きが文字の種類に応じたものになる",
        arguments: [
            ("A", VerticalGlyphOrientation.upright),
            ("1", .upright),
            ("(", .sideways),
            ("/", .sideways),
            ("—", .sideways),
            ("…", .sideways),
            ("（", .verticalForm),
            ("〜", .verticalForm),
            ("東", .verticalForm),
        ] as [(Character, VerticalGlyphOrientation)]
    )
    func orientation(
        character: Character,
        expected: VerticalGlyphOrientation
    ) {
        let orientation = VerticalGlyphOrientation(character)

        #expect(orientation == expected)
    }
}
