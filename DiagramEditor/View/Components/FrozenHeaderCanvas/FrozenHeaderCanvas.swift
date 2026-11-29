import SwiftUI

struct FrozenHeaderCanvas {
    let content: any FrozenHeaderCanvasContent
    let scrollPosition: CanvasScrollPosition
    /// `scrollPosition` に位置が無いときに、最初に表示する位置。本体の座標で、表示領域の左上に来る点を表す。
    var initialOffset: CGPoint?
    /// ピンチ操作で呼ぶ。引数は直前の呼び出しからの倍率。拡大・縮小しても、ピンチした位置の内容は動かない。
    var onMagnify: ((CGFloat) -> Void)?
    var onPointerEvent: ((CanvasPointerEvent) -> Void)?
    /// ドラッグ中にポインタが本体の左右の端に近づいたら、横へスクロールする。macOS だけで使う。
    ///
    /// `CanvasPointerEvent` の `translation` でドラッグを扱う画面では、スクロールすると内容とポインタの位置がずれるため使わない。
    var autoscrollsWhileDragging = false
    var onHover: ((CanvasLocation?) -> Void)?
    /// `.ignored` なら、メニューのショートカットなどへ渡す。
    var onKeyPress: ((CanvasKeyPress) -> KeyPress.Result)?
    /// macOS だけで使う。
    var onFocusChange: ((_ isFocused: Bool) -> Void)?
    /// 返した項目が空ならメニューを出さない。macOS だけで使う。
    var makeContextMenuItems: ((CanvasLocation) -> [CanvasMenuItem])?
    var cursor = CanvasCursor.arrow
    var editingField: CanvasEditingField?
    var revealRequest: CanvasRevealRequest?
    var pasteboardActions: CanvasPasteboardActions?

    static var backgroundColor: Color {
        #if os(macOS)
            Color(nsColor: .windowBackgroundColor)
        #else
            Color(uiColor: .systemBackground)
        #endif
    }
}

#if os(macOS)
    extension FrozenHeaderCanvas: NSViewRepresentable {
        func makeNSView(context: Context) -> FrozenHeaderCanvasView {
            .init(
                frame: .zero,
                scrollPosition: scrollPosition,
                initialOffset: initialOffset
            )
        }

        func updateNSView(
            _ view: FrozenHeaderCanvasView,
            context: Context
        ) {
            view.onMagnify = onMagnify
            view.onPointerEvent = onPointerEvent
            view.autoscrollsWhileDragging = autoscrollsWhileDragging
            view.onHover = onHover
            view.onKeyPress = onKeyPress
            view.onFocusChange = onFocusChange
            view.makeContextMenuItems = makeContextMenuItems
            view.pasteboardActions = pasteboardActions
            view.update(
                content: content,
                environment: context.environment,
                cursor: cursor,
                editingField: editingField,
                revealRequest: revealRequest
            )
        }
    }
#elseif os(iOS)
    extension FrozenHeaderCanvas: UIViewRepresentable {
        func makeUIView(context: Context) -> FrozenHeaderCanvasView {
            .init(
                frame: .zero,
                scrollPosition: scrollPosition,
                initialOffset: initialOffset
            )
        }

        func updateUIView(
            _ view: FrozenHeaderCanvasView,
            context: Context
        ) {
            view.onMagnify = onMagnify
            view.onPointerEvent = onPointerEvent
            view.onHover = onHover
            view.update(
                content: content,
                environment: context.environment,
                revealRequest: revealRequest
            )
        }
    }
#endif

#Preview {
    FrozenHeaderCanvas(
        content: PreviewCheckerboardContent(),
        scrollPosition: .init()
    )
}

private struct PreviewCheckerboardContent: FrozenHeaderCanvasContent {
    private static let cellSize: CGFloat = 40
    private static let cellCount = 50

    let bodySize = CGSize(
        width: cellSize * CGFloat(cellCount),
        height: cellSize * CGFloat(cellCount)
    )
    let rowHeaderWidth = cellSize
    let columnHeaderHeight = cellSize

    func draw(
        _ region: FrozenHeaderRegion,
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let color: Color =
            switch region {
            case .corner: .orange
            case .columnHeader: .red
            case .rowHeader: .blue
            case .body: .green
            }
        let spacing = UniformSpacing(spacing: Self.cellSize)
        let columns = spacing.indices(
            in: visibleRect.minX...visibleRect.maxX,
            through: Self.cellCount - 1
        )
        let rows = spacing.indices(
            in: visibleRect.minY...visibleRect.maxY,
            through: Self.cellCount - 1
        )
        let cells = columns.flatMap { column in
            rows
                .filter { ($0 + column).isMultiple(of: 2) }
                .map { row in
                    CGRect(
                        x: CGFloat(column) * Self.cellSize,
                        y: CGFloat(row) * Self.cellSize,
                        width: Self.cellSize,
                        height: Self.cellSize
                    )
                }
        }

        context.setFillColor(color.resolve(in: environment).cgColor)
        context.fill(cells)
    }
}
