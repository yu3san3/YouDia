import CoreGraphics

struct DiagramScale: Equatable {
    private static let range: ClosedRange<CGFloat> = 0.5...200

    /// 1 分あたりの横幅
    let horizontal: CGFloat
    /// 距離 1 あたりの高さ
    let vertical: CGFloat

    /// 値は `range` に収める。
    init(
        horizontal: CGFloat,
        vertical: CGFloat
    ) {
        self.horizontal = min(max(horizontal, Self.range.lowerBound), Self.range.upperBound)
        self.vertical = min(max(vertical, Self.range.lowerBound), Self.range.upperBound)
    }

    func scaled(
        horizontally horizontalFactor: CGFloat = 1,
        vertically verticalFactor: CGFloat = 1
    ) -> DiagramScale {
        .init(
            horizontal: horizontal * horizontalFactor,
            vertical: vertical * verticalFactor
        )
    }
}
