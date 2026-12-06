import CoreGraphics
import Testing

@testable import DiagramEditor

struct DiagramTrainDrawerTests {
    @Test(
        "線分を渡した場合、入る点が、始点が範囲内なら始点に、外から入るなら範囲の境界との交点に、範囲を通らないなら nil になる",
        arguments: [
            (CGPoint(x: 20, y: 20), CGPoint(x: 80, y: 80), CGPoint?(.init(x: 20, y: 20))),
            (CGPoint(x: -100, y: 0), CGPoint(x: 100, y: 200), CGPoint?(.init(x: 0, y: 100))),
            (CGPoint(x: 200, y: 0), CGPoint(x: 300, y: 100), CGPoint?.none),
        ]
    )
    func entryPoint(
        start: CGPoint,
        end: CGPoint,
        expectedPoint: CGPoint?
    ) {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

        let point = DiagramTrainDrawer.entryPoint(
            ofSegmentFrom: start,
            to: end,
            into: rect
        )

        #expect(point == expectedPoint)
    }
}
