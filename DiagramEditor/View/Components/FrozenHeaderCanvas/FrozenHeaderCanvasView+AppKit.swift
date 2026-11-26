#if os(macOS)
    import AppKit
    import SwiftUI

    final class FrozenHeaderCanvasView: NSView {
        private let scrollView = NSScrollView()
        private let documentView = FlippedView()
        private let canvasView: CanvasView
        private var magnificationAnchor: CGPoint?
        private var previousMagnification: CGFloat = 0

        var onMagnify: ((CGFloat) -> Void)?
        var onTapBody: ((CGPoint) -> Void)?
        var onHoverBody: ((CGPoint?) -> Void)?

        override var isFlipped: Bool { true }

        override init(frame frameRect: NSRect) {
            canvasView = .init(scrollView: scrollView)

            super.init(frame: frameRect)

            addSubview(canvasView)

            scrollView.automaticallyAdjustsContentInsets = false
            scrollView.drawsBackground = false
            scrollView.contentView.drawsBackground = false
            scrollView.hasVerticalScroller = true
            scrollView.autohidesScrollers = true
            scrollView.documentView = documentView
            scrollView.contentView.postsBoundsChangedNotifications = true
            addSubview(scrollView)

            scrollView.addGestureRecognizer(
                NSMagnificationGestureRecognizer(
                    target: self,
                    action: #selector(handleMagnification)
                )
            )
            documentView.addGestureRecognizer(
                NSClickGestureRecognizer(
                    target: self,
                    action: #selector(handleClick)
                )
            )

            addTrackingArea(
                NSTrackingArea(
                    rect: .zero,
                    options: [
                        .mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect,
                    ],
                    owner: self
                )
            )

            NotificationCenter.default.addObserver(
                self,
                selector: #selector(scrollViewDidScroll),
                name: NSView.boundsDidChangeNotification,
                object: scrollView.contentView
            )
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layout() {
            super.layout()

            scrollView.frame = bounds
            canvasView.frame = bounds
            layoutScrollContent(
                previousBodySize: nil,
                anchor: nil
            )
        }

        func update(
            content: any FrozenHeaderCanvasContent,
            environment: EnvironmentValues
        ) {
            let previousBodySize = canvasView.content?.bodySize
            let anchor = magnificationAnchor
            magnificationAnchor = nil

            canvasView.content = content
            canvasView.environment = environment
            layoutScrollContent(
                previousBodySize: previousBodySize,
                anchor: anchor
            )
        }

        private func layoutScrollContent(
            previousBodySize: CGSize?,
            anchor: CGPoint?
        ) {
            canvasView.needsDisplay = true

            guard let content = canvasView.content else { return }

            let previousOffset = scrollView.contentView.bounds.origin
            let layout = FrozenHeaderLayout(
                viewSize: bounds.size,
                content: content
            )
            scrollView.hasHorizontalScroller = !layout.loopsHorizontally
            documentView.setFrameSize(layout.scrollContentSize)

            let offset = layout.offset(
                adjusting: previousOffset,
                previousBodySize: previousBodySize,
                anchor: anchor
            )
            let currentOffset = scrollView.contentView.bounds.origin
            if offset != currentOffset {
                scroll(to: offset)
            }
        }

        private func scroll(to offset: CGPoint) {
            scrollView.contentView.scroll(to: offset)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }

        @objc private func scrollViewDidScroll() {
            if let content = canvasView.content {
                let offset = scrollView.contentView.bounds.origin
                let layout = FrozenHeaderLayout(
                    viewSize: bounds.size,
                    content: content
                )
                let normalizedOffset = layout.normalizedOffset(offset)
                if normalizedOffset != offset {
                    scroll(to: normalizedOffset)
                }
            }

            canvasView.needsDisplay = true
        }

        @objc private func handleMagnification(_ recognizer: NSMagnificationGestureRecognizer) {
            switch recognizer.state {
            case .began:
                previousMagnification = 0
            case .changed:
                break
            default:
                magnificationAnchor = nil
                return
            }
            let factor = 1 + recognizer.magnification - previousMagnification
            previousMagnification = recognizer.magnification
            guard factor > 0 else { return }

            magnificationAnchor = recognizer.location(in: self)
            onMagnify?(factor)
        }

        @objc private func handleClick(_ recognizer: NSClickGestureRecognizer) {
            let point = bodyPoint(at: recognizer.location(in: self))
            guard let point else { return }

            onTapBody?(point)
        }

        override func mouseMoved(with event: NSEvent) {
            let location = convert(event.locationInWindow, from: nil)
            onHoverBody?(bodyPoint(at: location))
        }

        override func mouseExited(with event: NSEvent) {
            onHoverBody?(nil)
        }

        private func bodyPoint(at location: CGPoint) -> CGPoint? {
            guard let content = canvasView.content else { return nil }

            return FrozenHeaderLayout(
                viewSize: bounds.size,
                content: content
            )
            .bodyPoint(
                at: location,
                offset: scrollView.contentView.bounds.origin
            )
        }
    }

    private final class CanvasView: NSView {
        var content: (any FrozenHeaderCanvasContent)?
        var environment = EnvironmentValues()

        private let scrollView: NSScrollView

        override var isFlipped: Bool { true }

        init(scrollView: NSScrollView) {
            self.scrollView = scrollView

            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func draw(_ dirtyRect: NSRect) {
            guard let context = NSGraphicsContext.current?.cgContext else { return }

            let backgroundColor = FrozenHeaderCanvas.backgroundColor.resolve(in: environment)
            context.setFillColor(backgroundColor.cgColor)
            context.fill(dirtyRect)

            guard let content else { return }

            FrozenHeaderLayout(
                viewSize: bounds.size,
                content: content
            )
            .draw(
                content,
                offset: scrollView.contentView.bounds.origin,
                context: context,
                environment: environment
            )
        }
    }

    private final class FlippedView: NSView {
        override var isFlipped: Bool { true }
    }
#endif
