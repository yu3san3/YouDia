import CoreGraphics
import SwiftUI

/// スクロール量は、見出しを含めた全体 (`scrollContentSize`) を native のスクロールビューで動かしたときの値をそのまま使う。
///
/// 横にループする内容では、本体を横に何周か並べた幅をスクロールさせ、スクロール量を `normalizedOffset(_:)` で中央付近の周に戻し続ける。
struct FrozenHeaderLayout {
    let scrollContentSize: CGSize

    private let headerSize: CGSize
    private let bodySize: CGSize
    private let visibleBodySize: CGSize
    private let maxOffset: CGPoint
    private let loopPeriod: CGFloat?

    var loopsHorizontally: Bool { loopPeriod != nil }

    /// 表示領域の座標で、本体が見えている範囲
    var visibleBodyFrame: CGRect {
        .init(
            origin: .init(
                x: headerSize.width,
                y: headerSize.height
            ),
            size: visibleBodySize
        )
    }

    private var visibleBodyCenter: CGPoint {
        .init(
            x: headerSize.width + visibleBodySize.width / 2,
            y: headerSize.height + visibleBodySize.height / 2
        )
    }

    init(
        viewSize: CGSize,
        content: some FrozenHeaderCanvasContent
    ) {
        let headerSize = CGSize(
            width: content.rowHeaderWidth,
            height: content.columnHeaderHeight
        )
        let bodySize = content.bodySize
        let visibleBodySize = CGSize(
            width: max(0, viewSize.width - headerSize.width),
            height: max(0, viewSize.height - headerSize.height)
        )
        let loopPeriod = content.loopsHorizontally && bodySize.width > 0 ? bodySize.width : nil
        let scrollBodyWidth = loopPeriod.map { period in
            period
                * Self.loopCount(
                    period: period,
                    visibleWidth: visibleBodySize.width
                )
        }
        let scrollContentSize = CGSize(
            width: headerSize.width + (scrollBodyWidth ?? bodySize.width),
            height: headerSize.height + bodySize.height
        )

        self.scrollContentSize = scrollContentSize
        self.headerSize = headerSize
        self.bodySize = bodySize
        self.visibleBodySize = visibleBodySize
        self.maxOffset = .init(
            x: max(0, scrollContentSize.width - viewSize.width),
            y: max(0, scrollContentSize.height - viewSize.height)
        )
        self.loopPeriod = loopPeriod
    }

    /// 本体の大きさが `previousBodySize` から変わった場合は、`anchor` の下にある本体の位置を保つスクロール量を返す。`anchor` が `nil` の場合は可視範囲の中心を保つ。
    /// 本体の大きさが変わらない場合は、`normalizedOffset(_:)` で直した値を返す。
    func offset(
        adjusting previousOffset: CGPoint,
        previousBodySize: CGSize?,
        anchor: CGPoint?
    ) -> CGPoint {
        let isBodyResized = previousBodySize.map { $0 != bodySize } ?? false
        guard
            let previousBodySize,
            isBodyResized
        else { return normalizedOffset(previousOffset) }

        return offset(
            keeping: anchor ?? visibleBodyCenter,
            previousOffset: previousOffset,
            previousBodySize: previousBodySize
        )
    }

    /// 横にループする内容では、同じ表示になるスクロール量のうち、左右どちらにも 1 周の半分以上スクロールできる値を返す。
    /// ループしない内容では `offset` をそのまま返す。
    func normalizedOffset(_ offset: CGPoint) -> CGPoint {
        guard let loopPeriod else { return offset }

        let lowerBound = loopPeriod / 2
        return .init(
            x: lowerBound
                + Self.positiveRemainder(
                    of: offset.x - lowerBound,
                    dividingBy: loopPeriod
                ),
            y: offset.y
        )
    }

    func offset(restoring savedOffset: CGPoint) -> CGPoint {
        normalizedOffset(clampedOffset(savedOffset))
    }

    /// `location` は表示領域の座標。見出しの上や表示領域の外でも、本体の座標系での位置を返す。
    func bodyPoint(
        at location: CGPoint,
        offset: CGPoint
    ) -> CGPoint {
        .init(
            x: location.x - headerSize.width + offset.x,
            y: location.y - headerSize.height + offset.y
        )
    }

    /// `location` は表示領域の座標。見出しの上なら見出しの領域の座標を返し、表示領域の外なら `nil` を返す。
    func canvasLocation(
        at location: CGPoint,
        offset: CGPoint
    ) -> CanvasLocation? {
        let isInsideView =
            location.x >= 0
            && location.y >= 0
            && location.x <= headerSize.width + visibleBodySize.width
            && location.y <= headerSize.height + visibleBodySize.height
        guard isInsideView else { return nil }

        let rawBodyPoint = bodyPoint(
            at: location,
            offset: offset
        )
        let bodyX =
            loopPeriod.map {
                Self.positiveRemainder(
                    of: rawBodyPoint.x,
                    dividingBy: $0
                )
            } ?? rawBodyPoint.x
        let bodyY = rawBodyPoint.y
        let isInRowHeader = location.x < headerSize.width
        let isInColumnHeader = location.y < headerSize.height

        switch (isInRowHeader, isInColumnHeader) {
        case (true, true):
            return .init(
                region: .corner,
                point: location
            )
        case (true, false):
            return .init(
                region: .rowHeader,
                point: .init(
                    x: location.x,
                    y: bodyY
                )
            )
        case (false, true):
            return .init(
                region: .columnHeader,
                point: .init(
                    x: bodyX,
                    y: location.y
                )
            )
        case (false, false):
            return .init(
                region: .body,
                point: .init(
                    x: bodyX,
                    y: bodyY
                )
            )
        }
    }

    /// ループする内容には使わない。
    func viewRect(
        ofBodyRect bodyRect: CGRect,
        offset: CGPoint
    ) -> CGRect {
        bodyRect.offsetBy(
            dx: headerSize.width - offset.x,
            dy: headerSize.height - offset.y
        )
    }

    /// 横にループする内容では、`bodyRect` がどの周の座標でも、可視範囲に最も近い周にあるものとして扱う。
    func offset(
        revealing bodyRect: CGRect,
        placement: CanvasRevealRequest.Placement,
        from offset: CGPoint
    ) -> CGPoint {
        let visibleRect = CGRect(origin: offset, size: visibleBodySize)
        let targetRect =
            loopPeriod.map { period in
                let loopShift = ((visibleRect.midX - bodyRect.midX) / period).rounded() * period
                return bodyRect.offsetBy(
                    dx: loopShift,
                    dy: 0
                )
            } ?? bodyRect
        var newOffset = offset
        let coversVisibleX =
            targetRect.minX <= visibleRect.minX && targetRect.maxX >= visibleRect.maxX
        let coversVisibleY =
            targetRect.minY <= visibleRect.minY && targetRect.maxY >= visibleRect.maxY
        let isOutsideVisibleX =
            targetRect.maxX <= visibleRect.minX || targetRect.minX >= visibleRect.maxX
        let alignsToLeadingEdge = placement == .leadingEdge && isOutsideVisibleX
        if alignsToLeadingEdge {
            newOffset.x = targetRect.minX
        } else if !coversVisibleX {
            if targetRect.minX < visibleRect.minX {
                newOffset.x = targetRect.minX
            } else if targetRect.maxX > visibleRect.maxX {
                newOffset.x = targetRect.maxX - visibleBodySize.width
            }
        }
        if !coversVisibleY {
            if targetRect.minY < visibleRect.minY {
                newOffset.y = targetRect.minY
            } else if targetRect.maxY > visibleRect.maxY {
                newOffset.y = targetRect.maxY - visibleBodySize.height
            }
        }
        return normalizedOffset(clampedOffset(newOffset))
    }

    /// `pointerLocation` は表示領域の座標。
    func autoscrollDelta(
        for autoscroll: CanvasAutoscroll,
        pointerLocation: CGPoint,
        step: CGFloat
    ) -> CGVector {
        let bodyFrame = visibleBodyFrame
        let deltaX =
            autoscroll.axes.contains(.horizontal)
            ? Self.autoscrollDelta(
                at: pointerLocation.x,
                within: bodyFrame.minX...bodyFrame.maxX,
                edgeWidth: autoscroll.edgeWidth,
                step: step
            ) : 0
        let deltaY =
            autoscroll.axes.contains(.vertical)
            ? Self.autoscrollDelta(
                at: pointerLocation.y,
                within: bodyFrame.minY...bodyFrame.maxY,
                edgeWidth: autoscroll.edgeWidth,
                step: step
            ) : 0
        return .init(
            dx: deltaX,
            dy: deltaY
        )
    }

    /// `context` は表示領域の左上を原点とし、y 軸を下向きにしておく。
    func draw(
        _ content: some FrozenHeaderCanvasContent,
        offset: CGPoint,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let bodyFrame = visibleBodyFrame
        let columnHeaderFrame = CGRect(
            origin: .init(x: headerSize.width, y: 0),
            size: .init(width: visibleBodySize.width, height: headerSize.height)
        )
        let rowHeaderFrame = CGRect(
            origin: .init(x: 0, y: headerSize.height),
            size: .init(width: headerSize.width, height: visibleBodySize.height)
        )
        let cornerFrame = CGRect(
            origin: .zero,
            size: headerSize
        )
        let regions: [(FrozenHeaderRegion, frame: CGRect, contentOrigin: CGPoint)] = [
            (.body, bodyFrame, offset),
            (.columnHeader, columnHeaderFrame, .init(x: offset.x, y: 0)),
            (.rowHeader, rowHeaderFrame, .init(x: 0, y: offset.y)),
            (.corner, cornerFrame, .zero),
        ]

        for (region, frame, contentOrigin) in regions where !frame.isEmpty {
            context.saveGState()
            context.clip(to: frame)
            context.translateBy(
                x: frame.minX - contentOrigin.x,
                y: frame.minY - contentOrigin.y
            )
            let visibleRect = CGRect(
                origin: contentOrigin,
                size: frame.size
            )
            let pieces = loopPieces(
                of: visibleRect,
                region: region
            )
            for piece in pieces {
                context.saveGState()
                context.translateBy(
                    x: piece.shift,
                    y: 0
                )
                context.clip(to: piece.rect)
                content.draw(
                    region,
                    in: visibleRect.offsetBy(
                        dx: -piece.shift,
                        dy: 0
                    ),
                    context: context,
                    environment: environment
                )
                context.restoreGState()
            }
            context.restoreGState()
        }
    }

    /// `normalizedOffset(_:)` が返すどのスクロール量からも、表示幅によらず左右に 1 周の半分以上スクロールできる周の数。
    private static func loopCount(
        period: CGFloat,
        visibleWidth: CGFloat
    ) -> CGFloat {
        (visibleWidth / period).rounded(.up) + 2
    }

    private static func autoscrollDelta(
        at coordinate: CGFloat,
        within visibleRange: ClosedRange<CGFloat>,
        edgeWidth: CGFloat,
        step: CGFloat
    ) -> CGFloat {
        if coordinate < visibleRange.lowerBound + edgeWidth {
            -step
        } else if coordinate > visibleRange.upperBound - edgeWidth {
            step
        } else {
            0
        }
    }

    private static func positiveRemainder(
        of value: CGFloat,
        dividingBy divisor: CGFloat
    ) -> CGFloat {
        let remainder = value.truncatingRemainder(dividingBy: divisor)
        return remainder < 0 ? remainder + divisor : remainder
    }

    /// `anchor` は表示領域の座標で表す。見出しの上にある場合は、本体の端にあるものとして扱う。
    private func offset(
        keeping anchor: CGPoint,
        previousOffset: CGPoint,
        previousBodySize: CGSize
    ) -> CGPoint {
        let anchorInVisibleBody = CGPoint(
            x: min(max(0, anchor.x - headerSize.width), visibleBodySize.width),
            y: min(max(0, anchor.y - headerSize.height), visibleBodySize.height)
        )
        let previousAnchorInBody = CGPoint(
            x: previousOffset.x + anchorInVisibleBody.x,
            y: previousOffset.y + anchorInVisibleBody.y
        )
        let ratio = CGPoint(
            x: previousBodySize.width > 0 ? previousAnchorInBody.x / previousBodySize.width : 0,
            y: previousBodySize.height > 0 ? previousAnchorInBody.y / previousBodySize.height : 0
        )
        let offset = CGPoint(
            x: ratio.x * bodySize.width - anchorInVisibleBody.x,
            y: ratio.y * bodySize.height - anchorInVisibleBody.y
        )

        return normalizedOffset(clampedOffset(offset))
    }

    private func clampedOffset(_ offset: CGPoint) -> CGPoint {
        let clampedY = min(max(0, offset.y), maxOffset.y)
        guard loopPeriod == nil else {
            return .init(
                x: offset.x,
                y: clampedY
            )
        }

        return .init(
            x: min(max(0, offset.x), maxOffset.x),
            y: clampedY
        )
    }

    /// 可視範囲を 1 周ごとに分け、各周の範囲を本体 1 周分の座標に直して返す。`shift` は各周の始まりの x 座標。
    private func loopPieces(
        of visibleRect: CGRect,
        region: FrozenHeaderRegion
    ) -> [(rect: CGRect, shift: CGFloat)] {
        let scrollsHorizontally = region == .body || region == .columnHeader
        guard
            let loopPeriod,
            scrollsHorizontally
        else { return [(visibleRect, 0)] }

        let firstLoop = Int((visibleRect.minX / loopPeriod).rounded(.down))
        let lastLoop = Int((visibleRect.maxX / loopPeriod).rounded(.up)) - 1
        guard firstLoop <= lastLoop else { return [] }

        return (firstLoop...lastLoop).map { loop in
            let shift = CGFloat(loop) * loopPeriod
            let loopRect = CGRect(
                x: shift,
                y: visibleRect.minY,
                width: loopPeriod,
                height: visibleRect.height
            )
            let rect = visibleRect.intersection(loopRect).offsetBy(
                dx: -shift,
                dy: 0
            )
            return (rect, shift)
        }
    }
}
