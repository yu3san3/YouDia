import CoreGraphics
import DiagramCore
import SwiftUI

struct DiagramCanvasContent: FrozenHeaderCanvasContent {
    private enum Const {
        static let stationColumnWidth: CGFloat = 70
        static let timeRowHeight: CGFloat = 20
        static let fontSize: CGFloat = 12
        static let textPadding: CGFloat = 2
        static let regularStationLineWidth: CGFloat = 1.2
        static let majorStationLineWidth: CGFloat = 2.5
        static let timeRowBorderWidth: CGFloat = 1
        static let gridColor = Color.gray.opacity(0.5)
        static let minimumGridSpacing: CGFloat = 4
        static let minutesPerHour = 60
        static let revealMargin: CGFloat = 160
        static let ringColor = Color.indigo
        static let hoverRingLineWidth: CGFloat = 1.5
        static let ringRadius: CGFloat = 6
        static let focusRingLineWidth: CGFloat = 2.5
        static let ringOutlineWidth: CGFloat = 2
    }

    let loopsHorizontally = true

    private let geometry: DiagramGeometry
    private let coordinates: DiagramCoordinates
    private let trainDrawer: DiagramTrainDrawer
    private let trainHitTester: DiagramTrainHitTester
    private let textRenderer: CanvasTextRenderer
    private let focusedPoint: CGPoint?
    private let hoveredPoint: CGPoint?

    var bodySize: CGSize {
        .init(
            width: coordinates.dayWidth,
            height: geometry.totalDistance * scale.vertical + DiagramCoordinates.verticalPadding * 2
        )
    }

    var rowHeaderWidth: CGFloat { Const.stationColumnWidth }

    var columnHeaderHeight: CGFloat { Const.timeRowHeight }

    var scale: DiagramScale { coordinates.scale }

    init(
        geometry: DiagramGeometry,
        scale: DiagramScale,
        shownDirections: Set<TrainDirection>,
        emphasizedTrainIDs: Set<Train.ID>,
        trainLabelVisibility: TrainLabelVisibility,
        focusedCell: TimetableCell? = nil,
        hoveredCell: TimetableCell? = nil
    ) {
        let coordinates = DiagramCoordinates(scale: scale)
        let trainPlacement = DiagramTrainPlacement(
            geometry: geometry,
            coordinates: coordinates,
            directions: shownDirections
        )
        let trainHitTester = DiagramTrainHitTester(trainPlacement: trainPlacement)

        self.geometry = geometry
        self.coordinates = coordinates
        self.trainDrawer = .init(
            trainPlacement: trainPlacement,
            lineStyles: geometry.lineStyles,
            emphasizedTrainIDs: emphasizedTrainIDs,
            labelVisibility: trainLabelVisibility
        )
        self.trainHitTester = trainHitTester
        self.textRenderer = .init(fontSize: Const.fontSize)
        self.focusedPoint = focusedCell.flatMap(trainHitTester.point)
        self.hoveredPoint =
            hoveredCell == focusedCell ? nil : hoveredCell.flatMap(trainHitTester.point)
    }

    func draw(
        _ region: FrozenHeaderRegion,
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        switch region {
        case .corner:
            break
        case .columnHeader:
            drawTimes(
                in: visibleRect,
                context: context,
                environment: environment
            )
        case .rowHeader:
            drawStations(
                in: visibleRect,
                context: context,
                environment: environment
            )
        case .body:
            // 周の外は切り取られるため、描く要素は周の中で選ぶ。
            let loopRect = visibleRect.intersection(
                .init(
                    x: 0,
                    y: visibleRect.minY,
                    width: bodySize.width,
                    height: visibleRect.height
                )
            )
            drawGrid(
                in: loopRect,
                context: context,
                environment: environment
            )
            trainDrawer.draw(
                in: loopRect,
                emphasizedLabelArea: visibleRect,
                context: context,
                environment: environment
            )
            if let hoveredPoint {
                drawRing(
                    at: hoveredPoint,
                    lineWidth: Const.hoverRingLineWidth,
                    context: context,
                    environment: environment
                )
            }
            if let focusedPoint {
                drawRing(
                    at: focusedPoint,
                    lineWidth: Const.focusRingLineWidth,
                    context: context,
                    environment: environment
                )
            }
        }
    }

    func offset(leftAlignedTo time: TrainTime) -> CGPoint {
        .init(
            x: DiagramGeometry.minute(of: time) * scale.horizontal,
            y: 0
        )
    }

    func hitTarget(
        at point: CGPoint,
        preferring preferredTrainIDs: Set<Train.ID>
    ) -> DiagramHitTarget? {
        trainHitTester.hitTarget(
            at: point,
            preferring: preferredTrainIDs
        )
    }

    func rectToReveal(for cell: TimetableCell) -> CGRect? {
        let point = trainHitTester.point(of: cell)
        return point.map { point in
            CGRect(
                origin: point,
                size: .zero
            )
            .insetBy(
                dx: -Const.revealMargin,
                dy: -Const.revealMargin
            )
        }
    }

    func nearestCell(
        to point: CGPoint,
        ofTrains trainIDs: Set<Train.ID>
    ) -> TimetableCell? {
        trainHitTester.nearestCell(
            to: point,
            ofTrains: trainIDs
        )
    }

    private static func stationLineWidth(of station: DiagramGeometry.StationMark) -> CGFloat {
        station.isMajor ? Const.majorStationLineWidth : Const.regularStationLineWidth
    }

    private func drawRing(
        at point: CGPoint,
        lineWidth: CGFloat,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let ringRects = [-coordinates.dayWidth, 0, coordinates.dayWidth].map { dayShift in
            CGRect(
                x: point.x + dayShift - Const.ringRadius,
                y: point.y - Const.ringRadius,
                width: Const.ringRadius * 2,
                height: Const.ringRadius * 2
            )
        }
        let outlineColor = FrozenHeaderCanvas.backgroundColor.resolve(in: environment).cgColor
        let resolvedRingColor = Const.ringColor.resolve(in: environment).cgColor

        context.saveGState()
        context.setLineDash(
            phase: 0,
            lengths: []
        )
        context.setStrokeColor(outlineColor)
        context.setLineWidth(lineWidth + Const.ringOutlineWidth * 2)
        for rect in ringRects {
            context.strokeEllipse(in: rect)
        }
        context.setStrokeColor(resolvedRingColor)
        context.setLineWidth(lineWidth)
        for rect in ringRects {
            context.strokeEllipse(in: rect)
        }
        context.restoreGState()
    }

    private func drawTimes(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let hourWidth = CGFloat(Const.minutesPerHour) * scale.horizontal
        let visibleHours = UniformSpacing(spacing: hourWidth).indices(
            in: visibleRect.minX...visibleRect.maxX,
            through: Int(DiagramGeometry.minutesPerDay) / Const.minutesPerHour
        )
        let textColor = Color.primary.resolve(in: environment).cgColor

        for hour in visibleHours {
            let labelRect = CGRect(
                x: CGFloat(hour) * hourWidth + Const.textPadding,
                y: 0,
                width: hourWidth - Const.textPadding * 2,
                height: Const.timeRowHeight
            )
            textRenderer.draw(
                String(hour),
                in: labelRect,
                alignment: .leading,
                color: textColor,
                context: context
            )
        }

        let borderY = Const.timeRowHeight - Const.timeRowBorderWidth / 2
        context.setStrokeColor(Const.gridColor.resolve(in: environment).cgColor)
        context.setLineWidth(Const.timeRowBorderWidth)
        context.strokeLineSegments(between: [
            .init(x: visibleRect.minX, y: borderY),
            .init(x: visibleRect.maxX, y: borderY),
        ])
    }

    private func drawStations(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let labelHeight = DiagramCoordinates.verticalPadding
        let textColor = Color.primary.resolve(in: environment).cgColor

        context.setStrokeColor(Const.gridColor.resolve(in: environment).cgColor)
        for station in geometry.stations {
            let lineY = coordinates.y(ofDistance: station.distance)
            let labelAreaRect = CGRect(
                x: 0,
                y: lineY - labelHeight,
                width: Const.stationColumnWidth,
                height: labelHeight * 2
            )
            guard labelAreaRect.intersects(visibleRect) else { continue }

            let labelMinY = station.isLabelBelowLine ? lineY : lineY - labelHeight
            let labelRect = CGRect(
                x: Const.textPadding,
                y: labelMinY,
                width: Const.stationColumnWidth - Const.textPadding * 2,
                height: labelHeight
            )
            textRenderer.draw(
                station.name,
                in: labelRect,
                alignment: .leading,
                color: textColor,
                context: context
            )
            context.setLineWidth(Self.stationLineWidth(of: station))
            context.strokeLineSegments(between: [
                .init(x: 0, y: lineY),
                .init(x: Const.stationColumnWidth, y: lineY),
            ])
        }
    }

    private func drawGrid(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        context.setStrokeColor(Const.gridColor.resolve(in: environment).cgColor)
        context.setLineDash(
            phase: 0,
            lengths: []
        )
        strokeStationLines(
            in: visibleRect,
            context: context
        )
        strokeMinuteLines(
            in: visibleRect,
            context: context
        )
        context.setLineDash(
            phase: 0,
            lengths: []
        )
    }

    private func strokeStationLines(
        in visibleRect: CGRect,
        context: CGContext
    ) {
        let stationsByLineWidth = Dictionary(grouping: geometry.stations) { station in
            Self.stationLineWidth(of: station)
        }
        for (lineWidth, stations) in stationsByLineWidth {
            let segments = stations.flatMap { station in
                let lineY = coordinates.y(ofDistance: station.distance)
                return [
                    CGPoint(
                        x: visibleRect.minX,
                        y: lineY
                    ),
                    CGPoint(
                        x: visibleRect.maxX,
                        y: lineY
                    ),
                ]
            }
            context.setLineWidth(lineWidth)
            context.strokeLineSegments(between: segments)
        }
    }

    private func strokeMinuteLines(
        in visibleRect: CGRect,
        context: CGContext
    ) {
        let gridTopY = DiagramCoordinates.verticalPadding
        let visibleTopY = max(gridTopY, visibleRect.minY)
        let visibleBottomY = min(
            coordinates.y(ofDistance: geometry.totalDistance),
            visibleRect.maxY
        )
        guard visibleTopY < visibleBottomY else { return }

        let visibleMinutes = UniformSpacing(spacing: scale.horizontal).indices(
            in: visibleRect.minX...visibleRect.maxX,
            through: Int(DiagramGeometry.minutesPerDay)
        )
        for style in GridLineStyle.allCases {
            let spacing = CGFloat(style.intervalMinutes) * scale.horizontal
            guard spacing >= Const.minimumGridSpacing else { continue }

            // 破線の模様が描く範囲によってずれないよう、破線の始まりを起点駅の線から 1 周期ごとの位置に揃える。
            let dashPeriod = style.dash.reduce(0, +)
            let dashAlignedTopY =
                dashPeriod > 0
                ? gridTopY + ((visibleTopY - gridTopY) / dashPeriod).rounded(.down) * dashPeriod
                : visibleTopY
            let segments =
                visibleMinutes
                .filter { style == GridLineStyle(minute: $0) }
                .flatMap { minute in
                    let x = CGFloat(minute) * scale.horizontal
                    return [
                        CGPoint(x: x, y: dashAlignedTopY),
                        CGPoint(x: x, y: visibleBottomY),
                    ]
                }
            context.setLineWidth(style.lineWidth)
            context.setLineDash(
                phase: 0,
                lengths: style.dash
            )
            context.strokeLineSegments(between: segments)
        }
    }
}

private enum GridLineStyle: CaseIterable {
    case hour
    case halfHour
    case tenMinutes
    case twoMinutes

    var intervalMinutes: Int {
        switch self {
        case .hour: 60
        case .halfHour: 30
        case .tenMinutes: 10
        case .twoMinutes: 2
        }
    }

    var lineWidth: CGFloat {
        switch self {
        case .hour: 2
        case .halfHour: 1.5
        case .tenMinutes: 1.2
        case .twoMinutes: 0.5
        }
    }

    var dash: [CGFloat] {
        switch self {
        case .hour, .halfHour: []
        case .tenMinutes, .twoMinutes: TrainType.LineStyle.dashed.dashPattern
        }
    }

    /// `minute` に引く縦線のうち、最も太い種類。縦線を引かない分は `nil`
    init?(minute: Int) {
        let style = Self.allCases.first { minute.isMultiple(of: $0.intervalMinutes) }
        guard let style else { return nil }

        self = style
    }
}
