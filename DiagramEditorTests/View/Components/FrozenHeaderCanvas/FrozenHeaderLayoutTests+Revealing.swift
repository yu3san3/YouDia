import CoreGraphics
import SwiftUI
import Testing

@testable import DiagramEditor

extension FrozenHeaderLayoutTests {
    struct RevealingTests {
        @Test("矩形が可視範囲の縦を覆っている場合、縦のスクロール量を変えず、横だけ動く")
        func keepYWhenRectCoversVisibleY() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(bodySize: .init(width: 2000, height: 2000))
            )

            let offset = layout.offset(
                revealing: .init(x: 300, y: 0, width: 100, height: 2000),
                placement: .nearestEdge,
                from: .init(x: 0, y: 500)
            )

            let expectedOffset = CGPoint(x: 200, y: 500)
            #expect(offset == expectedOffset)
        }

        @Test(
            "左端に寄せる場合、スクロール量は、外にある矩形では左端を揃える値に、一部が見える矩形では近い側の端を揃える値に、見えている矩形では元の値に、末尾の矩形ではスクロールできる上限になる",
            arguments: [
                (CGFloat(300), CGFloat(300)),
                (CGFloat(180), CGFloat(30)),
                (CGFloat(50), CGFloat(0)),
                (CGFloat(1950), CGFloat(1800)),
            ]
        )
        func revealLeading(
            rectX: CGFloat,
            expectedX: CGFloat
        ) {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(bodySize: .init(width: 2000, height: 2000))
            )

            let offset = layout.offset(
                revealing: .init(x: rectX, y: 0, width: 50, height: 2000),
                placement: .leadingEdge,
                from: .init(x: 0, y: 500)
            )

            let expectedOffset = CGPoint(x: expectedX, y: 500)
            #expect(offset == expectedOffset)
        }

        @Test("横にループする内容で、矩形が 0 時をまたいだ先の周で見えている場合、スクロール量が変わらない")
        func keepOffsetWhenLoopRectIsVisible() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let offset = layout.offset(
                revealing: .init(x: 50, y: 0, width: 20, height: 2000),
                placement: .nearestEdge,
                from: .init(x: 900, y: 500)
            )

            let expectedOffset = CGPoint(x: 900, y: 500)
            #expect(offset == expectedOffset)
        }

        @Test("横にループする内容で、矩形が 0 時をまたいだ先の周の方が近い場合、スクロール量が 0 時をまたいで近い側へ動く値になる")
        func revealLoopRectAcrossMidnight() {
            let layout = FrozenHeaderLayout(
                viewSize: .init(width: 300, height: 300),
                content: FrozenHeaderCanvasContentMock(
                    bodySize: .init(width: 1000, height: 2000),
                    loopsHorizontally: true
                )
            )

            let offset = layout.offset(
                revealing: .init(x: 100, y: 0, width: 20, height: 2000),
                placement: .nearestEdge,
                from: .init(x: 800, y: 500)
            )

            let expectedOffset = CGPoint(x: 920, y: 500)
            #expect(offset == expectedOffset)
        }
    }
}
