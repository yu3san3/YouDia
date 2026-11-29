import CoreGraphics
import Testing

@testable import DiagramEditor

struct UniformSpacingTests {
    @Test(
        "範囲を渡した場合、返る番号が範囲にかかる要素のうち 0 から最大の番号までのものになる",
        arguments: [
            (CGFloat(15)...CGFloat(35), 4, [1, 2, 3]),
            (CGFloat(-20)...CGFloat(5), 4, [0]),
            (CGFloat(35)...CGFloat(100), 4, [3, 4]),
            (CGFloat(60)...CGFloat(80), 4, []),
            (CGFloat(-30)...CGFloat(-10), 4, []),
            (CGFloat(0)...CGFloat(100), -1, []),
        ]
    )
    func indices(
        range: ClosedRange<CGFloat>,
        maxIndex: Int,
        expected: [Int]
    ) {
        let spacing = UniformSpacing(spacing: 10)

        let indices = spacing.indices(
            in: range,
            through: maxIndex
        )

        #expect(indices == expected)
    }
}
