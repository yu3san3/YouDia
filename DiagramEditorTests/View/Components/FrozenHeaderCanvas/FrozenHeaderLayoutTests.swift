import CoreGraphics
import SwiftUI
import Testing

@testable import DiagramEditor

struct FrozenHeaderLayoutTests {
    struct OffsetTests {
        @Test("本体が拡大された場合、スクロール量が可視範囲の中心を本体の同じ割合の位置に保つ値になる")
        func keepCenterOnZoomIn() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(bodySize: .init(width: 2000, height: 2000))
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
                content: FrozenHeaderCanvasContentMock(bodySize: .init(width: 2000, height: 2000))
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
                content: FrozenHeaderCanvasContentMock(bodySize: .init(width: 150, height: 150))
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
                content: FrozenHeaderCanvasContentMock(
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
                content: FrozenHeaderCanvasContentMock(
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
                content: FrozenHeaderCanvasContentMock(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let offset = layout.normalizedOffset(.init(x: offsetX, y: 50))

            let expectedOffset = CGPoint(x: expectedX, y: 50)
            #expect(offset == expectedOffset)
        }
    }

    struct CanvasLocationTests {
        @Test(
            "表示領域の座標を渡した場合、領域が位置で決まり、本体の座標がスクロール量を足した値になる。表示領域の外では nil になる",
            arguments: [
                (
                    CGPoint(x: 150, y: 120),
                    CanvasLocation?(.init(region: .body, point: .init(x: 450, y: 70)))
                ),
                (
                    CGPoint(x: 50, y: 200),
                    CanvasLocation?(.init(region: .rowHeader, point: .init(x: 50, y: 150)))
                ),
                (
                    CGPoint(x: 150, y: 20),
                    CanvasLocation?(.init(region: .columnHeader, point: .init(x: 450, y: 20)))
                ),
                (
                    CGPoint(x: 50, y: 20),
                    CanvasLocation?(.init(region: .corner, point: .init(x: 50, y: 20)))
                ),
                (CGPoint(x: 400, y: 120), nil),
            ]
        )
        func canvasLocation(
            location: CGPoint,
            expected: CanvasLocation?
        ) {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(bodySize: .init(width: 2000, height: 2000))
            )

            let canvasLocation = layout.canvasLocation(
                at: location,
                offset: .init(x: 400, y: 50)
            )

            #expect(canvasLocation == expected)
        }

        @Test("横にループする内容の場合、本体の座標の x が 1 周の中の位置になる")
        func canvasLocationOnLoop() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let canvasLocation = layout.canvasLocation(
                at: .init(x: 150, y: 120),
                offset: .init(x: 1400, y: 50)
            )

            let expectedLocation = CanvasLocation(region: .body, point: .init(x: 450, y: 70))
            #expect(canvasLocation == expectedLocation)
        }
    }

    struct AutoscrollDeltaTests {
        @Test(
            "ポインタが本体の端に近づいた場合、その軸だけを端の向きへ 1 歩動かす量になる。自動スクロールしない軸と本体の中ほどでは 0 になる",
            arguments: [
                (
                    Axis.Set([.horizontal, .vertical]), CGPoint(x: 200, y: 200),
                    CGVector(dx: 0, dy: 0)
                ),
                (
                    Axis.Set([.horizontal, .vertical]), CGPoint(x: 105, y: 295),
                    CGVector(dx: -12, dy: 12)
                ),
                (
                    Axis.Set([.horizontal, .vertical]), CGPoint(x: 50, y: 200),
                    CGVector(dx: -12, dy: 0)
                ),
                (Axis.Set.horizontal, CGPoint(x: 295, y: 295), CGVector(dx: 12, dy: 0)),
            ]
        )
        func autoscrollDelta(
            axes: Axis.Set,
            pointerLocation: CGPoint,
            expected: CGVector
        ) {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(bodySize: .init(width: 2000, height: 2000))
            )

            let delta = layout.autoscrollDelta(
                for: .init(
                    axes: axes,
                    edgeWidth: 10
                ),
                pointerLocation: pointerLocation,
                step: 12
            )

            #expect(delta == expected)
        }
    }

    struct ScrollContentSizeTests {
        @Test("横にループする内容の場合、スクロール幅が見出しと周の数ぶんの本体の幅の和になる")
        func scrollContentWidthOnLoop() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(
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
