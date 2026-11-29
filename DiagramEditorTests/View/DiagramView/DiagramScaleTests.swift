import CoreGraphics
import Testing

@testable import DiagramEditor

struct DiagramScaleTests {
    @Test(
        "範囲を超えて拡大・縮小した場合、倍率が範囲の端の値になる",
        arguments: [
            (CGFloat(100), CGFloat(200)),
            (CGFloat(0.01), CGFloat(0.5)),
        ]
    )
    func clamp(
        factor: CGFloat,
        expected: CGFloat
    ) {
        let scale = DiagramScale(
            horizontal: 10,
            vertical: 10
        )

        let scaled = scale.scaled(
            horizontally: factor,
            vertically: factor
        )

        let expectedScale = DiagramScale(
            horizontal: expected,
            vertical: expected
        )
        #expect(scaled == expectedScale)
    }
}
