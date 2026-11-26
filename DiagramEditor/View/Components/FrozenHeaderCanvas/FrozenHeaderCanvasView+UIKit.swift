#if os(iOS)
    import SwiftUI
    import UIKit

    final class FrozenHeaderCanvasView: UIView, UIScrollViewDelegate {
        private let scrollView = UIScrollView()
        private let canvasView: CanvasView
        private var magnificationAnchor: CGPoint?

        var onMagnify: ((CGFloat) -> Void)?
        var onTapBody: ((CGPoint) -> Void)?
        var onHoverBody: ((CGPoint?) -> Void)?

        override init(frame: CGRect) {
            canvasView = .init(scrollView: scrollView)

            super.init(frame: frame)

            canvasView.contentMode = .redraw
            addSubview(canvasView)

            scrollView.backgroundColor = .clear
            scrollView.contentInsetAdjustmentBehavior = .never
            scrollView.delegate = self
            scrollView.addGestureRecognizer(
                UIPinchGestureRecognizer(
                    target: self,
                    action: #selector(handlePinch)
                )
            )
            scrollView.addGestureRecognizer(
                UITapGestureRecognizer(
                    target: self,
                    action: #selector(handleTap)
                )
            )
            scrollView.addGestureRecognizer(
                UIHoverGestureRecognizer(
                    target: self,
                    action: #selector(handleHover)
                )
            )
            addSubview(scrollView)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()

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
            canvasView.setNeedsDisplay()

            guard let content = canvasView.content else { return }

            let previousOffset = scrollView.contentOffset
            let layout = FrozenHeaderLayout(
                viewSize: bounds.size,
                content: content
            )
            scrollView.showsHorizontalScrollIndicator = !layout.loopsHorizontally
            scrollView.contentSize = layout.scrollContentSize

            let offset = layout.offset(
                adjusting: previousOffset,
                previousBodySize: previousBodySize,
                anchor: anchor
            )
            let currentOffset = scrollView.contentOffset
            if offset != currentOffset {
                scrollView.contentOffset = offset
            }
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            if let content = canvasView.content {
                let offset = scrollView.contentOffset
                let layout = FrozenHeaderLayout(
                    viewSize: bounds.size,
                    content: content
                )
                let normalizedOffset = layout.normalizedOffset(offset)
                if normalizedOffset != offset {
                    scrollView.contentOffset = normalizedOffset
                }
            }

            canvasView.setNeedsDisplay()
        }

        @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard recognizer.state == .began || recognizer.state == .changed else {
                magnificationAnchor = nil
                return
            }
            let factor = recognizer.scale
            recognizer.scale = 1
            guard factor > 0 else { return }

            magnificationAnchor = recognizer.location(in: self)
            onMagnify?(factor)
        }

        @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
            let point = bodyPoint(at: recognizer.location(in: self))
            guard let point else { return }

            onTapBody?(point)
        }

        @objc private func handleHover(_ recognizer: UIHoverGestureRecognizer) {
            switch recognizer.state {
            case .began, .changed:
                onHoverBody?(bodyPoint(at: recognizer.location(in: self)))
            default:
                onHoverBody?(nil)
            }
        }

        private func bodyPoint(at location: CGPoint) -> CGPoint? {
            guard let content = canvasView.content else { return nil }

            return FrozenHeaderLayout(
                viewSize: bounds.size,
                content: content
            )
            .bodyPoint(
                at: location,
                offset: scrollView.contentOffset
            )
        }
    }

    private final class CanvasView: UIView {
        var content: (any FrozenHeaderCanvasContent)?
        var environment = EnvironmentValues()

        private let scrollView: UIScrollView

        init(scrollView: UIScrollView) {
            self.scrollView = scrollView

            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func draw(_ rect: CGRect) {
            guard let context = UIGraphicsGetCurrentContext() else { return }

            let backgroundColor = FrozenHeaderCanvas.backgroundColor.resolve(in: environment)
            context.setFillColor(backgroundColor.cgColor)
            context.fill(rect)

            guard let content else { return }

            FrozenHeaderLayout(
                viewSize: bounds.size,
                content: content
            )
            .draw(
                content,
                offset: scrollView.contentOffset,
                context: context,
                environment: environment
            )
        }
    }
#endif
