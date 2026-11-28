import CoreGraphics
import SwiftUI

/// スクロールのたびに可視範囲を描き直すため、`draw` は `visibleRect` の外にある要素を描く前に読み飛ばす。
protocol FrozenHeaderCanvasContent {
    var bodySize: CGSize { get }
    var rowHeaderWidth: CGFloat { get }
    var columnHeaderHeight: CGFloat { get }
    /// `true` の場合、本体と列見出しを `bodySize.width` を 1 周として横に繰り返し、横に端なくスクロールさせる。
    ///
    /// `draw` は周ごとに呼ばれ、周の境界の外に描いた部分は切り取られる。境界をまたぐ要素は、両端の周の座標でそれぞれ描く。
    var loopsHorizontally: Bool { get }

    /// `visibleRect` は領域自身の座標系での可視範囲。`columnHeader` は x 座標を、`rowHeader` は y 座標を `body` と共有する。
    /// 横にループする場合は、各周の座標で表した可視範囲の全体を渡すため、周の外にはみ出すことがある。
    func draw(
        _ region: FrozenHeaderRegion,
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    )
}

extension FrozenHeaderCanvasContent {
    var loopsHorizontally: Bool { false }
}

enum FrozenHeaderRegion {
    case corner
    case columnHeader
    case rowHeader
    case body
}
