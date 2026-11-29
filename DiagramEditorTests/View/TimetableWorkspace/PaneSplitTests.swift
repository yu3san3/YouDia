import CoreGraphics
import Testing

@testable import DiagramEditor

struct PaneSplitTests {
    @Test(
        "比率を渡した場合、先頭のペインの長さが、境界を除いた長さに比率を掛けた値を、どちらのペインも最小の長さを下回らない範囲に収めた値になる",
        arguments: [
            (CGFloat(0.5), CGFloat(496)),
            (CGFloat(0.1), CGFloat(200)),
            (CGFloat(0.95), CGFloat(792)),
        ]
    )
    func firstPaneLength(
        fraction: CGFloat,
        expectedLength: CGFloat
    ) {
        let split = TimetableWorkspaceView.PaneSplit(
            totalLength: 1000,
            dividerThickness: 8,
            minPaneLength: 200
        )

        let length = split.firstPaneLength(fraction: fraction)

        #expect(length == expectedLength)
    }

    @Test("境界を最小の長さより手前までドラッグした場合、比率が先頭のペインを最小の長さにする値になる")
    func fractionClampedToMinimum() {
        let split = TimetableWorkspaceView.PaneSplit(
            totalLength: 1000,
            dividerThickness: 8,
            minPaneLength: 200
        )

        let fraction = split.fraction(firstPaneLength: 50)

        let length = split.firstPaneLength(fraction: fraction)
        #expect(length == 200)
    }
}
