#if os(macOS)
    import AppKit
    import SwiftUI

    final class FrozenHeaderCanvasView: NSView {
        private enum Const {
            static let dragThreshold: CGFloat = 3
            static let autoscrollInterval: TimeInterval = 0.05
            static let autoscrollStep: CGFloat = 12
            /// 見えている範囲の右端・下端ちょうどの点は、範囲の外の見えていない列や行に当たるため、少し内側に収める。
            static let visibleEdgeInset: CGFloat = 0.5
        }

        var autoscroll: CanvasAutoscroll?
        var onMagnify: ((CGFloat) -> Void)?
        var onPointerEvent: ((CanvasPointerEvent) -> Void)?
        var onHover: ((CanvasLocation?) -> Void)?
        var onKeyPress: ((CanvasKeyPress) -> KeyPress.Result)?
        var onFocusChange: ((_ isFocused: Bool) -> Void)?
        var makeContextMenuItems: ((CanvasLocation) -> [CanvasMenuItem])?
        var pasteboardActions: CanvasPasteboardActions?

        private let scrollView = NSScrollView()
        private let documentView = PointerEventView()
        private let canvasView: CanvasView
        private let editingTextField = EditingTextField()
        private let scrollPosition: CanvasScrollPosition
        private let initialOffset: CGPoint?
        private var magnificationAnchor: CGPoint?
        private var previousMagnification: CGFloat = 0
        private var isLiveScrolling = false
        private var pointerDown: PointerDown?
        private var autoscrollTimer: Timer?
        /// 表示領域の座標
        private var lastDragLocation: CGPoint?
        private var cursor = CanvasCursor.arrow
        private var editingField: CanvasEditingField?
        private var revealRequest: CanvasRevealRequest?
        private var hasRestoredScrollPosition = false

        override var isFlipped: Bool { true }

        override var acceptsFirstResponder: Bool { true }

        private var currentLayout: FrozenHeaderLayout? {
            canvasView.content.map { content in
                FrozenHeaderLayout(
                    viewSize: bounds.size,
                    content: content
                )
            }
        }

        private var scrollOffset: CGPoint {
            scrollView.contentView.bounds.origin
        }

        init(
            frame frameRect: NSRect,
            scrollPosition: CanvasScrollPosition,
            initialOffset: CGPoint?
        ) {
            canvasView = .init(scrollView: scrollView)
            self.scrollPosition = scrollPosition
            self.initialOffset = initialOffset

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

            editingTextField.isHidden = true
            editingTextField.onCommit = { [weak self] move in
                self?.commitEditing(move: move)
            }
            editingTextField.onCancel = { [weak self] in
                self?.cancelEditing()
            }
            addSubview(editingTextField)

            scrollView.addGestureRecognizer(
                NSMagnificationGestureRecognizer(
                    target: self,
                    action: #selector(handleMagnification)
                )
            )
            documentView.onMouseDown = { [weak self] event in self?.handleMouseDown(event) }
            documentView.onMouseDragged = { [weak self] event in self?.handleMouseDragged(event) }
            documentView.onMouseUp = { [weak self] event in self?.handleMouseUp(event) }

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
                selector: #selector(scrollViewWillStartLiveScroll),
                name: NSScrollView.willStartLiveScrollNotification,
                object: scrollView
            )
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(scrollViewDidEndLiveScroll),
                name: NSScrollView.didEndLiveScrollNotification,
                object: scrollView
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
            layoutEditingTextField()
        }

        func update(
            content: any FrozenHeaderCanvasContent,
            environment: EnvironmentValues,
            cursor: CanvasCursor,
            editingField: CanvasEditingField?,
            revealRequest: CanvasRevealRequest?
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
            updateCursor(cursor)
            updateEditingField(editingField)
            updateRevealRequest(revealRequest)
        }

        override func rightMouseDown(with event: NSEvent) {
            prepareContextMenu(for: event)
            super.rightMouseDown(with: event)
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            let location = convert(
                event.locationInWindow,
                from: nil
            )
            let canvasLocation = currentLayout?.canvasLocation(
                at: location,
                offset: scrollOffset
            )
            let items = canvasLocation.flatMap { makeContextMenuItems?($0) } ?? []
            guard !items.isEmpty else { return nil }

            let menu = NSMenu()
            for item in items {
                switch item {
                case let .action(title, checkState, perform):
                    let menuItem = ClosureMenuItem(
                        title: title,
                        perform: perform
                    )
                    menuItem.state =
                        switch checkState {
                        case .off: .off
                        case .on: .on
                        case .mixed: .mixed
                        }
                    menu.addItem(menuItem)

                case .separator:
                    menu.addItem(.separator())
                }
            }
            return menu
        }

        override func mouseMoved(with event: NSEvent) {
            let location = convert(
                event.locationInWindow,
                from: nil
            )
            onHover?(
                currentLayout?.canvasLocation(
                    at: location,
                    offset: scrollOffset
                )
            )
        }

        override func mouseExited(with event: NSEvent) {
            onHover?(nil)
            NSCursor.arrow.set()
        }

        override func becomeFirstResponder() -> Bool {
            let didBecome = super.becomeFirstResponder()
            if didBecome {
                onFocusChange?(true)
            }
            return didBecome
        }

        override func resignFirstResponder() -> Bool {
            let didResign = super.resignFirstResponder()
            if didResign {
                onFocusChange?(false)
            }
            return didResign
        }

        override func keyDown(with event: NSEvent) {
            let keyPress = CanvasKeyPress(event)
            let cancelsDrag = (pointerDown?.isDragging ?? false) && keyPress?.key == .escape
            if cancelsDrag {
                cancelDrag()
                return
            }

            let result = keyPress.map { onKeyPress?($0) ?? .ignored } ?? .ignored
            if result != .handled {
                super.keyDown(with: event)
            }
        }

        @objc func copy(_ sender: Any?) {
            pasteboardActions?.copy()
        }

        @objc func cut(_ sender: Any?) {
            pasteboardActions?.cut()
        }

        @objc func paste(_ sender: Any?) {
            pasteboardActions?.paste()
        }

        private func layoutScrollContent(
            previousBodySize: CGSize?,
            anchor: CGPoint?
        ) {
            canvasView.needsDisplay = true

            guard let layout = currentLayout else { return }

            let previousOffset = scrollOffset
            scrollView.hasHorizontalScroller = !layout.loopsHorizontally
            documentView.setFrameSize(layout.scrollContentSize)

            if !hasRestoredScrollPosition {
                guard !bounds.isEmpty else { return }

                hasRestoredScrollPosition = true
                let offsetToRestore = scrollPosition.offset ?? initialOffset ?? previousOffset
                let restoredOffset = layout.offset(restoring: offsetToRestore)
                if restoredOffset != scrollOffset {
                    scroll(to: restoredOffset)
                }
                return
            }

            let offset = layout.offset(
                adjusting: previousOffset,
                previousBodySize: previousBodySize,
                anchor: anchor
            )
            if offset != scrollOffset {
                scroll(to: offset)
            }
        }

        private func scroll(to offset: CGPoint) {
            scrollView.contentView.scroll(to: offset)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }

        @objc private func scrollViewDidScroll() {
            if let layout = currentLayout {
                let normalizedOffset = layout.normalizedOffset(scrollOffset)
                if normalizedOffset != scrollOffset {
                    scroll(to: normalizedOffset)
                }
            }
            if hasRestoredScrollPosition {
                scrollPosition.offset = scrollOffset
            }

            canvasView.needsDisplay = true
            layoutEditingTextField()
        }

        @objc private func scrollViewWillStartLiveScroll() {
            isLiveScrolling = true
        }

        @objc private func scrollViewDidEndLiveScroll() {
            isLiveScrolling = false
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
            let isValidFactor = factor > 0
            // ライブスクロール中にアプリがスクロール量を変えると、スクロールビューが古い座標で上書きし、表示が飛ぶ。
            // そのため、ライブスクロール中の倍率の変化は捨てる。
            guard
                isValidFactor,
                !isLiveScrolling
            else { return }

            magnificationAnchor = recognizer.location(in: self)
            onMagnify?(factor)
        }

        private func handleMouseDown(_ event: NSEvent) {
            let isControlClick = event.modifierFlags.contains(.control)
            if isControlClick {
                prepareContextMenu(for: event)
            }
            let contextMenu = isControlClick ? menu(for: event) : nil
            if let contextMenu {
                NSMenu.popUpContextMenu(
                    contextMenu,
                    with: event,
                    for: self
                )
                return
            }

            window?.makeFirstResponder(self)

            let location = convert(
                event.locationInWindow,
                from: nil
            )
            let canvasLocation = currentLayout?.canvasLocation(
                at: location,
                offset: scrollOffset
            )
            guard let canvasLocation else { return }

            pointerDown = .init(
                viewLocation: location,
                canvasLocation: canvasLocation,
                modifiers: .init(event.modifierFlags),
                clickCount: event.clickCount
            )
        }

        private func handleMouseDragged(_ event: NSEvent) {
            guard var pointerDown else { return }

            let location = convert(
                event.locationInWindow,
                from: nil
            )
            if !pointerDown.isDragging {
                let distance = hypot(
                    location.x - pointerDown.viewLocation.x,
                    location.y - pointerDown.viewLocation.y
                )
                guard distance >= Const.dragThreshold else { return }

                pointerDown.isDragging = true
                self.pointerDown = pointerDown
                onPointerEvent?(
                    .dragBegan(
                        pointerDown.canvasLocation,
                        modifiers: pointerDown.modifiers
                    )
                )
            }
            let position = dragPosition(
                at: location,
                from: pointerDown
            )
            onPointerEvent?(
                .dragChanged(
                    translation: position.translation,
                    bodyPoint: position.bodyPoint
                )
            )
            updateAutoscroll(pointerLocation: location)
        }

        private func handleMouseUp(_ event: NSEvent) {
            guard let pointerDown else { return }

            self.pointerDown = nil
            stopAutoscroll()
            let location = convert(
                event.locationInWindow,
                from: nil
            )
            if pointerDown.isDragging {
                let position = dragPosition(
                    at: location,
                    from: pointerDown
                )
                onPointerEvent?(
                    .dragEnded(
                        translation: position.translation,
                        bodyPoint: position.bodyPoint
                    )
                )
            } else {
                onPointerEvent?(
                    .click(
                        pointerDown.canvasLocation,
                        modifiers: pointerDown.modifiers,
                        clickCount: pointerDown.clickCount
                    )
                )
            }
        }

        private func cancelDrag() {
            pointerDown = nil
            stopAutoscroll()
            onPointerEvent?(.dragCancelled)
        }

        /// `location` は表示領域の座標。
        private func dragPosition(
            at location: CGPoint,
            from pointerDown: PointerDown
        ) -> (translation: CGSize, bodyPoint: CGPoint) {
            let translation = CGSize(
                width: location.x - pointerDown.viewLocation.x,
                height: location.y - pointerDown.viewLocation.y
            )
            guard let layout = currentLayout else { return (translation, location) }

            let bodyFrame = layout.visibleBodyFrame
            let clampedX = min(
                max(
                    location.x,
                    bodyFrame.minX
                ),
                bodyFrame.maxX - Const.visibleEdgeInset
            )
            let clampedY = min(
                max(
                    location.y,
                    bodyFrame.minY
                ),
                bodyFrame.maxY - Const.visibleEdgeInset
            )
            let clampedLocation = CGPoint(
                x: clampedX,
                y: clampedY
            )
            let bodyPoint = layout.bodyPoint(
                at: clampedLocation,
                offset: scrollOffset
            )
            return (translation, bodyPoint)
        }

        private func updateAutoscroll(pointerLocation: CGPoint) {
            lastDragLocation = pointerLocation
            guard autoscrollTimer == nil else { return }

            let timer = Timer(
                timeInterval: Const.autoscrollInterval,
                repeats: true
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.scrollTowardDraggedEdge()
                }
            }
            RunLoop.main.add(
                timer,
                forMode: .common
            )
            autoscrollTimer = timer
        }

        /// `NSView.autoscroll(with:)` はスクロールビュー全体の外に出るまでスクロールせず、行見出しの上では止まるため使わない。
        private func scrollTowardDraggedEdge() {
            guard
                let autoscroll,
                let pointerDown,
                let lastDragLocation,
                let layout = currentLayout
            else { return }

            let bodyFrame = layout.visibleBodyFrame
            let stepX =
                autoscroll.axes.contains(.horizontal)
                ? autoscrollStep(
                    for: lastDragLocation.x,
                    within: bodyFrame.minX...bodyFrame.maxX,
                    edgeWidth: autoscroll.edgeWidth
                ) : 0
            let stepY =
                autoscroll.axes.contains(.vertical)
                ? autoscrollStep(
                    for: lastDragLocation.y,
                    within: bodyFrame.minY...bodyFrame.maxY,
                    edgeWidth: autoscroll.edgeWidth
                ) : 0
            let maxOffsetX = max(
                documentView.frame.width - scrollView.contentView.bounds.width,
                0
            )
            let maxOffsetY = max(
                documentView.frame.height - scrollView.contentView.bounds.height,
                0
            )
            let offsetX = min(
                max(
                    scrollOffset.x + stepX,
                    0
                ),
                maxOffsetX
            )
            let offsetY = min(
                max(
                    scrollOffset.y + stepY,
                    0
                ),
                maxOffsetY
            )
            let offset = CGPoint(
                x: offsetX,
                y: offsetY
            )
            guard offset != scrollOffset else { return }

            scroll(to: offset)
            let position = dragPosition(
                at: lastDragLocation,
                from: pointerDown
            )
            onPointerEvent?(
                .dragChanged(
                    translation: position.translation,
                    bodyPoint: position.bodyPoint
                )
            )
        }

        private func autoscrollStep(
            for coordinate: CGFloat,
            within visibleRange: ClosedRange<CGFloat>,
            edgeWidth: CGFloat
        ) -> CGFloat {
            if coordinate < visibleRange.lowerBound + edgeWidth {
                -Const.autoscrollStep
            } else if coordinate > visibleRange.upperBound - edgeWidth {
                Const.autoscrollStep
            } else {
                0
            }
        }

        private func stopAutoscroll() {
            autoscrollTimer?.invalidate()
            autoscrollTimer = nil
            lastDragLocation = nil
        }

        private func prepareContextMenu(for event: NSEvent) {
            let location = convert(
                event.locationInWindow,
                from: nil
            )
            let canvasLocation = currentLayout?.canvasLocation(
                at: location,
                offset: scrollOffset
            )
            guard let canvasLocation else { return }

            onPointerEvent?(.secondaryClick(canvasLocation))
            if makeContextMenuItems != nil {
                window?.makeFirstResponder(self)
            }
        }

        private func updateCursor(_ newCursor: CanvasCursor) {
            guard newCursor != cursor else { return }

            cursor = newCursor
            switch newCursor {
            case .arrow: NSCursor.arrow.set()
            case .openHand: NSCursor.openHand.set()
            case .closedHand: NSCursor.closedHand.set()
            }
        }

        private func updateEditingField(_ newEditingField: CanvasEditingField?) {
            let isSameField = newEditingField?.id == editingField?.id
            editingField = newEditingField
            guard !isSameField else {
                layoutEditingTextField()
                return
            }

            guard let newEditingField else {
                editingTextField.isHidden = true
                window?.makeFirstResponder(self)
                return
            }

            editingTextField.stringValue = newEditingField.initialText
            editingTextField.isHidden = false
            layoutEditingTextField()
            window?.makeFirstResponder(editingTextField)
            editingTextField.currentEditor()?.selectedRange = NSRange(
                location: newEditingField.initialText.utf16.count,
                length: 0
            )
        }

        private func layoutEditingTextField() {
            guard
                let editingField,
                let layout = currentLayout
            else { return }

            editingTextField.frame = layout.viewRect(
                ofBodyRect: editingField.bodyRect,
                offset: scrollOffset
            )
        }

        private func commitEditing(move: CanvasEditingField.CommitMove) {
            guard let editingField else { return }

            let text = editingTextField.stringValue
            self.editingField = nil
            editingTextField.isHidden = true
            let isFocusMovingElsewhere = move == .none
            if !isFocusMovingElsewhere {
                window?.makeFirstResponder(self)
            }
            editingField.onCommit(text, move)
        }

        private func cancelEditing() {
            guard let editingField else { return }

            self.editingField = nil
            editingTextField.isHidden = true
            window?.makeFirstResponder(self)
            editingField.onCancel()
        }

        private func updateRevealRequest(_ newRevealRequest: CanvasRevealRequest?) {
            guard newRevealRequest != revealRequest else { return }

            revealRequest = newRevealRequest
            guard
                let newRevealRequest,
                let layout = currentLayout
            else { return }

            let offset = layout.offset(
                revealing: newRevealRequest.bodyRect,
                placement: newRevealRequest.placement,
                from: scrollOffset
            )
            if offset != scrollOffset {
                scroll(to: offset)
            }
        }
    }

    extension FrozenHeaderCanvasView: NSMenuItemValidation {
        func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
            switch menuItem.action {
            case #selector(copy(_:)): pasteboardActions?.canCopy ?? false
            case #selector(cut(_:)): pasteboardActions?.canCut ?? false
            case #selector(paste(_:)): pasteboardActions?.canPaste ?? false
            default: true
            }
        }
    }

    private struct PointerDown {
        let viewLocation: CGPoint
        let canvasLocation: CanvasLocation
        let modifiers: CanvasModifiers
        let clickCount: Int
        var isDragging = false
    }

    private final class CanvasView: NSView {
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

    private final class PointerEventView: NSView {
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

    private final class ClosureMenuItem: NSMenuItem {
        private let perform: () -> Void

        init(
            title: String,
            perform: @escaping () -> Void
        ) {
            self.perform = perform

            super.init(
                title: title,
                action: #selector(performAction),
                keyEquivalent: ""
            )
            target = self
        }

        @available(*, unavailable)
        required init(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        @objc private func performAction() {
            perform()
        }
    }

    private final class EditingTextField: NSTextField {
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

    extension EditingTextField: NSTextFieldDelegate {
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

    extension CanvasModifiers {
        fileprivate init(_ flags: NSEvent.ModifierFlags) {
            var modifiers: CanvasModifiers = []
            if flags.contains(.shift) { modifiers.insert(.shift) }
            if flags.contains(.command) { modifiers.insert(.command) }
            if flags.contains(.option) { modifiers.insert(.option) }
            if flags.contains(.control) { modifiers.insert(.control) }
            self = modifiers
        }
    }

    extension CanvasKeyPress {
        private static let escapeKeyCode: UInt16 = 53

        fileprivate init?(_ event: NSEvent) {
            let key: Key
            switch event.specialKey {
            case .upArrow: key = .upArrow
            case .downArrow: key = .downArrow
            case .leftArrow: key = .leftArrow
            case .rightArrow: key = .rightArrow
            case .carriageReturn, .enter: key = .returnKey
            case .tab: key = .tab
            case .backTab: key = .tab
            case .delete, .deleteForward: key = .delete
            case nil:
                if event.keyCode == Self.escapeKeyCode {
                    key = .escape
                } else if let character = event.charactersIgnoringModifiers?.first {
                    key = .character(character)
                } else {
                    return nil
                }
            default:
                return nil
            }
            self.init(
                key: key,
                modifiers: .init(event.modifierFlags)
            )
        }
    }
#endif
