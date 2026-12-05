#if os(macOS)
    import CoreGraphics
    import SwiftUI
    import Testing

    @testable import DiagramEditor

    @MainActor
    struct FrozenHeaderCanvasViewTests {
        @Test("下端までスクロールした状態で本体が縮小された場合、スクロール量が縮小前のスクロール量から計算した値になる")
        func keepOffsetOnZoomOutAtBottom() {
            let scrollPosition = CanvasScrollPosition()
            let seededOffset = CGPoint(x: 1480, y: 700)
            scrollPosition.offset = seededOffset
            let view = FrozenHeaderCanvasView(
                frame: .init(x: 0, y: 0, width: 400, height: 400),
                scrollPosition: scrollPosition,
                initialOffset: nil
            )
            view.layout()
            let previousBodySize = CGSize(width: 1000, height: 1000)
            view.update(
                content: FrozenHeaderCanvasContentMock(
                    bodySize: previousBodySize,
                    loopsHorizontally: true
                ),
                environment: .init(),
                cursor: .arrow,
                editingField: nil,
                revealRequest: nil
            )
            let previousOffset = scrollPosition.offset

            let content = FrozenHeaderCanvasContentMock(
                bodySize: .init(width: 970, height: 970),
                loopsHorizontally: true
            )
            view.update(
                content: content,
                environment: .init(),
                cursor: .arrow,
                editingField: nil,
                revealRequest: nil
            )

            let expectedOffset = FrozenHeaderLayout(
                viewSize: view.bounds.size,
                content: content
            )
            .offset(
                adjusting: previousOffset ?? .zero,
                previousBodySize: previousBodySize,
                anchor: nil
            )
            #expect(previousOffset == seededOffset)
            #expect(scrollPosition.offset == expectedOffset)
        }
    }
#endif
