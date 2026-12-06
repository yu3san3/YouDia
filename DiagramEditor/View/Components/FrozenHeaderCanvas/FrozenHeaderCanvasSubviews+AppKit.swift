#if os(macOS)
    import AppKit
    import SwiftUI

    extension FrozenHeaderCanvasView {
        final class CanvasView: NSView {
            var content: (any FrozenHeaderCanvasContent)?
            var environment = EnvironmentValues()

            private let scrollView: NSScrollView

            override var isFlipped: Bool { true }

            init(scrollView: NSScrollView) {
                self.scrollView = scrollView

                super.init(frame: .zero)

                clipsToBounds = true
            }

            @available(*, unavailable)
            required init?(coder: NSCoder) {
                fatalError("init(coder:) has not been implemented")
            }

            override func draw(_ dirtyRect: NSRect) {
                let context = NSGraphicsContext.current?.cgContext
                guard let context else { return }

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

        final class PointerEventView: NSView {
            var onMouseDown: ((NSEvent) -> Void)?
            var onMouseDragged: ((NSEvent) -> Void)?
            var onMouseUp: ((NSEvent) -> Void)?

            override var isFlipped: Bool { true }

            override func mouseDown(with event: NSEvent) {
                onMouseDown?(event)
            }

            override func mouseDragged(with event: NSEvent) {
                onMouseDragged?(event)
            }

            override func mouseUp(with event: NSEvent) {
                onMouseUp?(event)
            }
        }

        final class EditingTextField: NSTextField {
            var onCommit: ((CanvasEditingField.CommitMove) -> Void)?
            var onCancel: (() -> Void)?

            init() {
                super.init(frame: .zero)

                delegate = self
                alignment = .center
                focusRingType = .exterior
                font = .monospacedDigitSystemFont(
                    ofSize: 11,
                    weight: .regular
                )
            }

            @available(*, unavailable)
            required init?(coder: NSCoder) {
                fatalError("init(coder:) has not been implemented")
            }
        }
    }

    extension FrozenHeaderCanvasView.EditingTextField: NSTextFieldDelegate {
        func control(
            _ control: NSControl,
            textView: NSTextView,
            doCommandBy commandSelector: Selector
        ) -> Bool {
            switch commandSelector {
            case #selector(NSResponder.insertNewline(_:)):
                onCommit?(.nextRow)

            case #selector(NSResponder.insertTab(_:)):
                onCommit?(.nextColumn)

            case #selector(NSResponder.insertBacktab(_:)):
                onCommit?(.previousColumn)

            case #selector(NSResponder.cancelOperation(_:)):
                onCancel?()

            default:
                return false
            }
            return true
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            guard !isHidden else { return }

            onCommit?(.none)
        }
    }
#endif
