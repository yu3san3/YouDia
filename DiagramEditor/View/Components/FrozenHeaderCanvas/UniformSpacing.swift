import CoreGraphics

struct UniformSpacing {
    let spacing: CGFloat

    /// `range` にかかる要素の番号を、`0...maxIndex` に収めて返す。番号 `i` の要素は `i * spacing` から始まる。
    func indices(
        in range: ClosedRange<CGFloat>,
        through maxIndex: Int
    ) -> [Int] {
        guard spacing > 0 else { return [] }

        let first = max(0, Int((range.lowerBound / spacing).rounded(.down)))
        let last = min(maxIndex, Int((range.upperBound / spacing).rounded(.down)))
        guard first <= last else { return [] }

        return Array(first...last)
    }
}
