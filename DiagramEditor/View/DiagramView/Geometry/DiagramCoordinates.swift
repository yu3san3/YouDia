import CoreGraphics

struct DiagramCoordinates {
    /// 起点駅の上と終点駅の下に空ける余白
    static let verticalPadding: CGFloat = 20

    let scale: DiagramScale

    var dayWidth: CGFloat { DiagramGeometry.minutesPerDay * scale.horizontal }

    func y(ofDistance distance: CGFloat) -> CGFloat {
        Self.verticalPadding + distance * scale.vertical
    }

    func point(fromGeometry point: CGPoint) -> CGPoint {
        .init(
            x: point.x * scale.horizontal,
            y: y(ofDistance: point.y)
        )
    }

    func rect(fromGeometry rect: CGRect) -> CGRect {
        .init(
            x: rect.minX * scale.horizontal,
            y: y(ofDistance: rect.minY),
            width: rect.width * scale.horizontal,
            height: rect.height * scale.vertical
        )
    }
}
