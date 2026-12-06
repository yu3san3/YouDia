import Testing

@testable import DiagramEditor

struct VerticalTextLayoutTests {
    @Test(
        "列に収まる文字列の場合、列が改行と行数の上限で分かれる",
        arguments: [
            ("あいう", [["あ", "い", "う"]]),
            ("あいうえお", [["あ", "い", "う"], ["え", "お"]]),
            ("あ\nいう", [["あ"], ["い", "う"]]),
            ("あ\n\nい", [["あ"], [], ["い"]]),
        ] as [(String, [[Character]])]
    )
    func columns(
        text: String,
        expected: [[Character]]
    ) {
        let layout = VerticalTextLayout(
            rowCount: 3,
            maxColumnCount: 3
        )

        let columns = layout.columns(of: text)

        #expect(columns == expected)
    }

    @Test("末尾が改行の文字列の場合、末尾の改行が列を作らない")
    func columnsEndingWithNewline() {
        let layout = VerticalTextLayout(
            rowCount: 3,
            maxColumnCount: 3
        )

        let columns = layout.columns(of: "あ\n")

        let expected: [[Character]] = [["あ"]]
        #expect(columns == expected)
    }

    @Test(
        "列の上限を超える文字列の場合、最後の列の末尾が省略記号になる",
        arguments: [
            ("あいうえおかき", [["あ", "い", "う"], ["え", "お", "…"]]),
            ("あいう\nえ\nお", [["あ", "い", "う"], ["え", "…"]]),
        ] as [(String, [[Character]])]
    )
    func columnsOverflowing(
        text: String,
        expected: [[Character]]
    ) {
        let layout = VerticalTextLayout(
            rowCount: 3,
            maxColumnCount: 2
        )

        let columns = layout.columns(of: text)

        #expect(columns == expected)
    }
}
