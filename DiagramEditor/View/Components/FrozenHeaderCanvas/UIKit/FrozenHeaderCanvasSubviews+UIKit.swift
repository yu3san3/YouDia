#if os(iOS)
    import SwiftUI
    import UIKit

    extension FrozenHeaderCanvasView {
        final class CanvasView: UIView {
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
                let context = UIGraphicsGetCurrentContext()
                guard let context else { return }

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
    }
#endif
