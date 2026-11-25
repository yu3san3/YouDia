import CoreGraphics
import SwiftUI
import Testing

@testable import DiagramEditor

private enum Mock {
    struct Content: FrozenHeaderCanvasContent {
        let bodySize: CGSize
        let rowHeaderWidth: CGFloat = 100
        let columnHeaderHeight: CGFloat = 100
        var loopsHorizontally = false

        func draw(
            _ region: FrozenHeaderRegion,
            in visibleRect: CGRect,
            context: CGContext,
            environment: EnvironmentValues
        ) {}
    }
}

struct FrozenHeaderLayoutTests {
    struct OffsetTests {
        @Test("本体が拡大された場合、スクロール量が可視範囲の中心を本体の同じ割合の位置に保つ値になる")
        func keepCenterOnZoomIn() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(bodySize: .init(width: 2000, height: 2000))
            )

            let offset = layout.offset(
                adjusting: .init(x: 400, y: 0),
                previousBodySize: .init(width: 1000, height: 1000),
                anchor: nil
            )

            let expectedOffset = CGPoint(x: 900, y: 100)
            #expect(offset == expectedOffset)
        }

        @Test("ピンチした位置を基準に本体が拡大された場合、スクロール量がその位置の下にある本体の点を動かさない値になる")
        func keepAnchorOnZoomIn() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(bodySize: .init(width: 2000, height: 2000))
            )

            let offset = layout.offset(
                adjusting: .init(x: 400, y: 0),
                previousBodySize: .init(width: 1000, height: 1000),
                anchor: .init(x: 120, y: 250)
            )

            let expectedOffset = CGPoint(x: 820, y: 150)
            #expect(offset == expectedOffset)
        }

        @Test("本体が縮小されて表示領域に収まる場合、スクロール量が 0 になる")
        func clampOnZoomOut() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(bodySize: .init(width: 150, height: 150))
            )

            let offset = layout.offset(
                adjusting: .init(x: 800, y: 800),
                previousBodySize: .init(width: 1000, height: 1000),
                anchor: nil
            )

            #expect(offset == .zero)
        }

        @Test("横にループする内容で本体が拡大された場合、スクロール量が可視範囲の中心を保ち、x を 1 周の半分から 1 周半までに直した値になる")
        func adjustOnLoopZoomIn() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(
                    bodySize: .init(width: 2000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let offset = layout.offset(
                adjusting: .init(x: 1450, y: 0),
                previousBodySize: .init(width: 1000, height: 1000),
                anchor: nil
            )

            let expectedOffset = CGPoint(x: 1000, y: 100)
            #expect(offset == expectedOffset)
        }

        @Test("横にループする内容で本体の大きさが変わらない場合、スクロール量が同じ表示になる値に直るだけになる")
        func adjustOnLoopSameBodySize() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let offset = layout.offset(
                adjusting: .init(x: 2100, y: 50),
                previousBodySize: .init(width: 1000, height: 2000),
                anchor: .init(x: 150, y: 150)
            )

            let expectedOffset = CGPoint(x: 1100, y: 50)
            #expect(offset == expectedOffset)
        }
    }

    struct NormalizedOffsetTests {
        @Test(
            "横にループする内容の場合、スクロール量の x が 1 周の半分から 1 周半までの、同じ表示になる値に直る",
            arguments: [
                (CGFloat(0), CGFloat(1000)),
                (CGFloat(2100), CGFloat(1100)),
                (CGFloat(500), CGFloat(500)),
                (CGFloat(-300), CGFloat(700)),
                (CGFloat(1500), CGFloat(500)),
            ]
        )
        func normalizedOffsetOnLoop(
            offsetX: CGFloat,
            expectedX: CGFloat
        ) {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let offset = layout.normalizedOffset(.init(x: offsetX, y: 50))

            let expectedOffset = CGPoint(x: expectedX, y: 50)
            #expect(offset == expectedOffset)
        }
    }

    struct BodyPointTests {
        @Test(
            "表示領域の座標を渡した場合、本体の座標が本体の上ではスクロール量を足した値に、見出しの上では nil になる",
            arguments: [
                (CGPoint(x: 150, y: 120), CGPoint?(CGPoint(x: 450, y: 70))),
                (CGPoint(x: 50, y: 200), nil),
            ]
        )
        func bodyPoint(
            location: CGPoint,
            expected: CGPoint?
        ) {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(bodySize: .init(width: 2000, height: 2000))
            )

            let point = layout.bodyPoint(
                at: location,
                offset: .init(x: 400, y: 50)
            )

            #expect(point == expected)
        }

        @Test("横にループする内容の場合、本体の座標の x が 1 周の中の位置になる")
        func bodyPointOnLoop() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let point = layout.bodyPoint(
                at: .init(x: 150, y: 120),
                offset: .init(x: 1400, y: 50)
            )

            let expectedPoint = CGPoint(x: 450, y: 70)
            #expect(point == expectedPoint)
        }
    }

    struct ScrollContentSizeTests {
        @Test("横にループする内容の場合、スクロール幅が見出しと周の数ぶんの本体の幅の和になる")
        func scrollContentWidthOnLoop() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: Mock.Content(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let width = layout.scrollContentSize.width

            let expectedWidth: CGFloat = 3100
            #expect(width == expectedWidth)
        }
    }
}
