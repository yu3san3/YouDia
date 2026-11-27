#if os(macOS)
    import AppKit
    import SwiftUI

    final class FrozenHeaderPrintView: NSView {
        private let content: any FrozenHeaderCanvasContent
        private let environment: EnvironmentValues

        override var isFlipped: Bool { true }

        init(
            content: any FrozenHeaderCanvasContent,
            environment: EnvironmentValues
        ) {
            self.content = content
            var lightEnvironment = environment
            lightEnvironment.colorScheme = .light
            self.environment = lightEnvironment

            super.init(
                frame: .init(
                    x: 0,
                    y: 0,
                    width: content.rowHeaderWidth + content.bodySize.width,
                    height: content.columnHeaderHeight + content.bodySize.height
                )
            )
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func draw(_ dirtyRect: NSRect) {
            guard let context = NSGraphicsContext.current?.cgContext else { return }

            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(dirtyRect)

            let headerSize = CGSize(
                width: content.rowHeaderWidth,
                height: content.columnHeaderHeight
            )
            let bodySize = content.bodySize
            let regionRects: [(FrozenHeaderRegion, CGRect)] = [
                (.corner, .init(origin: .zero, size: headerSize)),
                (
                    .columnHeader,
                    .init(
                        x: headerSize.width,
                        y: 0,
                        width: bodySize.width,
                        height: headerSize.height
                    )
                ),
                (
                    .rowHeader,
                    .init(
                        x: 0, y: headerSize.height, width: headerSize.width, height: bodySize.height
                    )
                ),
                (
                    .body,
                    .init(origin: .init(x: headerSize.width, y: headerSize.height), size: bodySize)
                ),
            ]
            for (region, regionRect) in regionRects {
                let visibleRect = regionRect.intersection(dirtyRect)
                guard !visibleRect.isNull else { continue }

                context.saveGState()
                context.clip(to: visibleRect)
                context.translateBy(x: regionRect.minX, y: regionRect.minY)
                content.draw(
                    region,
                    in: visibleRect.offsetBy(dx: -regionRect.minX, dy: -regionRect.minY),
                    context: context,
                    environment: environment
                )
                context.restoreGState()
            }
        }
    }
#endif
