import SwiftUI

struct FrozenHeaderCanvas {
    let content: any FrozenHeaderCanvasContent
    /// ピンチ操作で呼ぶ。引数は直前の呼び出しからの倍率。拡大・縮小しても、ピンチした位置の内容は動かない。
    var onMagnify: ((CGFloat) -> Void)?
    /// 本体をクリック・タップしたときに呼ぶ。引数は本体の座標。
    var onTapBody: ((CGPoint) -> Void)?
    /// ポインタが動いたときに呼ぶ。引数は本体の座標で、ポインタが本体の外にある場合は `nil`。
    var onHoverBody: ((CGPoint?) -> Void)?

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
            .init(frame: .zero)
        }

        func updateNSView(
            _ view: FrozenHeaderCanvasView,
            context: Context
        ) {
            view.onMagnify = onMagnify
            view.onTapBody = onTapBody
            view.onHoverBody = onHoverBody
            view.update(
                content: content,
                environment: context.environment
            )
        }
    }
#elseif os(iOS)
    extension FrozenHeaderCanvas: UIViewRepresentable {
        func makeUIView(context: Context) -> FrozenHeaderCanvasView {
            .init(frame: .zero)
        }

        func updateUIView(
            _ view: FrozenHeaderCanvasView,
            context: Context
        ) {
            view.onMagnify = onMagnify
            view.onTapBody = onTapBody
            view.onHoverBody = onHoverBody
            view.update(
                content: content,
                environment: context.environment
            )
        }
    }
#endif

#Preview {
    FrozenHeaderCanvas(content: PreviewCheckerboardContent())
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
