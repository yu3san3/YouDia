import CoreGraphics
import SwiftUI

@testable import DiagramEditor

struct FrozenHeaderCanvasContentMock: FrozenHeaderCanvasContent {
    let bodySize: CGSize
    let rowHeaderWidth: CGFloat = 100
    let columnHeaderHeight: CGFloat = 100
    var loopsHorizontally = false

    func draw(
        _ region: FrozenHeaderRegion,
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {}
}
