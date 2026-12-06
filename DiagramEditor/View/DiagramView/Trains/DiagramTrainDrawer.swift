import CoreGraphics
import DiagramCore
import SwiftUI

/// 同じ駅に同時に停車する列車の線が隠れないよう、停車中の横線を長い順に描いてから、走行中の線を描く。
struct DiagramTrainDrawer {
    private enum Const {
        static let lineWidth: CGFloat = 1
        static let emphasizedLineWidth: CGFloat = 3.5
        static let boldLineWidthScale: CGFloat = 2
        static let minimumContrastRatio: Float = 4.5
        static let stopMarkRadius: CGFloat = 2.5
        static let labelFontSize: CGFloat = 11
        static let emphasizedLabelFontSize: CGFloat = 14
        static let emphasizedLabelMargin: CGFloat = 16
        static let labelOffset = CGPoint(x: 4, y: -6)
        static let emphasizedLabelOffset = CGPoint(x: 4, y: -8)
        static let labelOutlineWidth: CGFloat = 2.5
        /// 1 分あたりの横幅がこれより狭いと、丸印と列車名が重なって読めず、描く時間も長くなるため描かない。
        static let minimumHorizontalScaleForDetails: CGFloat = 4
    }

    static let maximumLineWidth = max(
        Const.emphasizedLineWidth,
        Const.lineWidth * Const.boldLineWidthScale
    )

    private let trainPlacement: DiagramTrainPlacement
    private let lineStyles: [DiagramGeometry.LineStyle]
    private let emphasizedTrainIDs: Set<Train.ID>
    private let labelVisibility: TrainLabelVisibility
    private let labelRenderer: CanvasTextRenderer
    private let emphasizedLabelRenderer: CanvasTextRenderer

    private var coordinates: DiagramCoordinates { trainPlacement.coordinates }

    private var dayShifts: [CGFloat] { trainPlacement.dayShifts }

    init(
        trainPlacement: DiagramTrainPlacement,
        lineStyles: [DiagramGeometry.LineStyle],
        emphasizedTrainIDs: Set<Train.ID>,
        labelVisibility: TrainLabelVisibility
    ) {
        self.trainPlacement = trainPlacement
        self.lineStyles = lineStyles
        self.emphasizedTrainIDs = emphasizedTrainIDs
        self.labelVisibility = labelVisibility
        self.labelRenderer = .init(fontSize: Const.labelFontSize)
        self.emphasizedLabelRenderer = .init(
            fontSize: Const.emphasizedLabelFontSize,
            fontType: .emphasizedSystem
        )
    }

    func draw(
        in visibleRect: CGRect,
        emphasizedLabelArea: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let background = FrozenHeaderCanvas.backgroundColor.resolve(in: environment)
        let style = lineStyleResolver(
            background: background,
            environment: environment
        )
        let visibleTrains = trainPlacement.visibleTrains(
            in: visibleRect,
            margin: Self.maximumLineWidth
        )
        let trains = visibleTrains.map { trainPath, polylines in
            DrawnTrain(
                trainPath: trainPath,
                polylines: polylines,
                style: style(trainPath)
            )
        }
        let backgroundColor = background.cgColor

        drawDwells(
            of: trains,
            lineWidth: Const.lineWidth,
            context: context
        )
        drawRuns(
            of: trains,
            lineWidth: Const.lineWidth,
            context: context
        )
        drawStopMarks(
            of: trains,
            in: visibleRect,
            backgroundColor: backgroundColor,
            context: context
        )
        let isScaleLargeEnoughForLabels =
            coordinates.scale.horizontal >= Const.minimumHorizontalScaleForDetails
        let showsLabels = isScaleLargeEnoughForLabels && labelVisibility == .allTrains
        for trainPath in trainPlacement.trainPaths
        where showsLabels && !emphasizedTrainIDs.contains(trainPath.id) {
            drawLabel(
                of: trainPath,
                color: style(trainPath).color,
                outlineColor: backgroundColor,
                in: visibleRect,
                context: context
            )
        }

        let emphasizedTrains = trains.filter { emphasizedTrainIDs.contains($0.trainPath.id) }
        drawJoinedLines(
            of: emphasizedTrains,
            lineWidth: Const.emphasizedLineWidth,
            context: context
        )
        drawStopMarks(
            of: emphasizedTrains,
            in: visibleRect,
            backgroundColor: backgroundColor,
            context: context
        )
        for trainPath in trainPlacement.trainPaths(of: emphasizedTrainIDs) {
            drawLabelAtVisibleEntry(
                of: trainPath,
                color: style(trainPath).color,
                outlineColor: backgroundColor,
                in: emphasizedLabelArea,
                context: context
            )
        }
    }

    private func lineStyleResolver(
        background: Color.Resolved,
        environment: EnvironmentValues
    ) -> (DiagramGeometry.TrainPath) -> ResolvedLineStyle {
        let styles = lineStyles.map { style in
            ResolvedLineStyle(
                color: style.color
                    .resolve(in: environment)
                    .lightened(
                        toContrastRatio: Const.minimumContrastRatio,
                        against: background
                    )
                    .cgColor,
                dash: style.dash,
                lineWidthScale: style.isBold ? Const.boldLineWidthScale : 1
            )
        }
        let unknownTypeStyle = ResolvedLineStyle(
            color: Color.primary.resolve(in: environment).cgColor,
            dash: [],
            lineWidthScale: 1
        )
        return { trainPath in
            styles.indices.contains(trainPath.typeIndex)
                ? styles[trainPath.typeIndex] : unknownTypeStyle
        }
    }

    /// 描く回数を減らすため、同じ長さの横線は種別ごとにまとめて描く。
    private func drawDwells(
        of trains: [DrawnTrain],
        lineWidth: CGFloat,
        context: CGContext
    ) {
        let dwells = trains.flatMap { train in
            train.polylines.flatMap { polyline in
                let points = polyline.points.map(coordinates.point(fromGeometry:))
                return zip(points, points.dropFirst())
                    .filter { start, end in start.y == end.y && start.x < end.x }
                    .map { start, end in Dwell(start: start, end: end, train: train) }
            }
        }
        let sortedDwells = dwells.sorted { lhs, rhs in
            lhs.length != rhs.length
                ? lhs.length > rhs.length
                : lhs.train.trainPath.typeIndex < rhs.train.trainPath.typeIndex
        }
        let batches = sortedDwells.reduce(into: [[Dwell]]()) { batches, dwell in
            let isSameType =
                batches.last?.last?.train.trainPath.typeIndex == dwell.train.trainPath.typeIndex
            if isSameType {
                batches[batches.count - 1].append(dwell)
            } else {
                batches.append([dwell])
            }
        }

        for batch in batches {
            guard let style = batch.first?.train.style else { continue }

            context.setLineWidth(lineWidth * style.lineWidthScale)
            context.setStrokeColor(style.color)
            context.setLineDash(
                phase: 0,
                lengths: style.dash
            )
            context.strokeLineSegments(between: batch.flatMap { [$0.start, $0.end] })
        }
        context.setLineDash(
            phase: 0,
            lengths: []
        )
    }

    private func drawRuns(
        of trains: [DrawnTrain],
        lineWidth: CGFloat,
        context: CGContext
    ) {
        for train in trains {
            let path = CGMutablePath()
            for polyline in train.polylines {
                let points = polyline.points.map(coordinates.point(fromGeometry:))
                var penPoint: CGPoint?
                for (start, end) in zip(points, points.dropFirst()) where start.y != end.y {
                    if penPoint != start {
                        path.move(to: start)
                    }
                    path.addLine(to: end)
                    penPoint = end
                }
            }
            guard !path.isEmpty else { continue }

            context.setLineWidth(lineWidth * train.style.lineWidthScale)
            context.setStrokeColor(train.style.color)
            context.setLineDash(
                phase: 0,
                lengths: train.style.dash
            )
            context.addPath(path)
            context.strokePath()
        }
        context.setLineDash(
            phase: 0,
            lengths: []
        )
    }

    private func drawJoinedLines(
        of trains: [DrawnTrain],
        lineWidth: CGFloat,
        context: CGContext
    ) {
        context.saveGState()
        context.setLineJoin(.round)
        for train in trains {
            let path = CGMutablePath()
            for polyline in train.polylines {
                path.addLines(between: polyline.points.map(coordinates.point(fromGeometry:)))
            }

            context.setLineWidth(lineWidth)
            context.setStrokeColor(train.style.color)
            context.setLineDash(
                phase: 0,
                lengths: train.style.dash
            )
            context.addPath(path)
            context.strokePath()
        }
        context.restoreGState()
    }

    /// 描く回数を減らすため、丸印は種別ごとにまとめて描く。
    private func drawStopMarks(
        of trains: [DrawnTrain],
        in visibleRect: CGRect,
        backgroundColor: CGColor,
        context: CGContext
    ) {
        guard coordinates.scale.horizontal >= Const.minimumHorizontalScaleForDetails else { return }

        let trainsByType = Dictionary(grouping: trains, by: \.trainPath.typeIndex)
            .sorted { $0.key < $1.key }
            .map(\.value)

        context.setLineWidth(Const.lineWidth)
        context.setFillColor(backgroundColor)
        for trainsOfType in trainsByType {
            guard let style = trainsOfType.first?.style else { continue }

            let path = CGMutablePath()
            for center in trainsOfType.flatMap(\.trainPath.stopMarks).map(
                coordinates.point(fromGeometry:))
            {
                let rect = CGRect(
                    x: center.x - Const.stopMarkRadius,
                    y: center.y - Const.stopMarkRadius,
                    width: Const.stopMarkRadius * 2,
                    height: Const.stopMarkRadius * 2
                )
                for shift in dayShifts {
                    let shiftedRect = rect.offsetBy(
                        dx: shift,
                        dy: 0
                    )
                    guard shiftedRect.intersects(visibleRect) else { continue }

                    path.addEllipse(in: shiftedRect)
                }
            }
            guard !path.isEmpty else { continue }

            context.addPath(path)
            context.fillPath()
            context.setStrokeColor(style.color)
            context.addPath(path)
            context.strokePath()
        }
    }

    private func drawLabel(
        of trainPath: DiagramGeometry.TrainPath,
        color: CGColor,
        outlineColor: CGColor,
        in visibleRect: CGRect,
        context: CGContext
    ) {
        let label = trainPath.label
        guard
            !label.isEmpty,
            let firstPolyline = trainPath.polylines.first
        else { return }

        let maxLabelReach = CGFloat(label.count + 1) * Const.labelFontSize
        let roughLabelBounds = coordinates.rect(fromGeometry: firstPolyline.bounds)
            .insetBy(dx: -maxLabelReach, dy: -maxLabelReach)
        let isRoughlyVisible = dayShifts.contains { shift in
            roughLabelBounds
                .offsetBy(
                    dx: shift,
                    dy: 0
                )
                .intersects(visibleRect)
        }
        guard isRoughlyVisible else { return }

        let scaledPoints = firstPolyline.points.map(coordinates.point(fromGeometry:))
        let firstRun = zip(scaledPoints, scaledPoints.dropFirst()).first { $0.y != $1.y }
        guard let (start, end) = firstRun else { return }

        let reach = labelRenderer.width(of: label) + Const.labelFontSize
        let labelBounds = CGRect(origin: start, size: .zero).insetBy(dx: -reach, dy: -reach)
        let angle = atan2(end.y - start.y, end.x - start.x)

        for shift in dayShifts {
            let shiftedLabelBounds = labelBounds.offsetBy(
                dx: shift,
                dy: 0
            )
            guard shiftedLabelBounds.intersects(visibleRect) else { continue }

            context.saveGState()
            context.translateBy(
                x: start.x + shift,
                y: start.y
            )
            context.rotate(by: angle)
            labelRenderer.draw(
                label,
                baselineOrigin: Const.labelOffset,
                color: color,
                outline: .init(
                    color: outlineColor,
                    width: Const.labelOutlineWidth
                ),
                context: context
            )
            context.restoreGState()
        }
    }

    private func drawLabelAtVisibleEntry(
        of trainPath: DiagramGeometry.TrainPath,
        color: CGColor,
        outlineColor: CGColor,
        in area: CGRect,
        context: CGContext
    ) {
        let label = trainPath.label
        guard !label.isEmpty else { return }

        let labelArea = area.insetBy(
            dx: Const.emphasizedLabelMargin,
            dy: Const.emphasizedLabelMargin
        )
        guard !labelArea.isNull else { return }

        let runs = dayShifts.flatMap { shift in
            trainPath.polylines.flatMap { polyline in
                let points = polyline.points.map { point in
                    let scaledPoint = coordinates.point(fromGeometry: point)
                    return CGPoint(
                        x: scaledPoint.x + shift,
                        y: scaledPoint.y
                    )
                }
                return zip(points, points.dropFirst()).filter { start, end in start.y != end.y }
            }
        }
        let anchor =
            runs
            .compactMap { start, end -> (point: CGPoint, angle: CGFloat)? in
                let entryPoint = Self.entryPoint(
                    ofSegmentFrom: start,
                    to: end,
                    into: labelArea
                )
                guard let entryPoint else { return nil }

                let angle = atan2(
                    end.y - start.y,
                    end.x - start.x
                )
                return (point: entryPoint, angle: angle)
            }
            .min { $0.point.x < $1.point.x }
        guard let anchor else { return }

        context.saveGState()
        context.translateBy(
            x: anchor.point.x,
            y: anchor.point.y
        )
        context.rotate(by: anchor.angle)
        emphasizedLabelRenderer.draw(
            label,
            baselineOrigin: Const.emphasizedLabelOffset,
            color: color,
            outline: .init(
                color: outlineColor,
                width: Const.labelOutlineWidth
            ),
            context: context
        )
        context.restoreGState()
    }

    static func entryPoint(
        ofSegmentFrom start: CGPoint,
        to end: CGPoint,
        into rect: CGRect
    ) -> CGPoint? {
        let delta = CGVector(
            dx: end.x - start.x,
            dy: end.y - start.y
        )
        let boundaries: [(direction: CGFloat, distanceInside: CGFloat)] = [
            (-delta.dx, start.x - rect.minX),
            (delta.dx, rect.maxX - start.x),
            (-delta.dy, start.y - rect.minY),
            (delta.dy, rect.maxY - start.y),
        ]
        var entry: CGFloat = 0
        var exit: CGFloat = 1
        for (direction, distanceInside) in boundaries {
            if direction == 0 {
                guard distanceInside >= 0 else { return nil }

                continue
            }
            let progress = distanceInside / direction
            if direction < 0 {
                entry = max(entry, progress)
            } else {
                exit = min(exit, progress)
            }
        }
        guard entry <= exit else { return nil }

        return .init(
            x: start.x + delta.dx * entry,
            y: start.y + delta.dy * entry
        )
    }
}

private struct ResolvedLineStyle {
    let color: CGColor
    let dash: [CGFloat]
    let lineWidthScale: CGFloat
}

private struct Dwell {
    let start: CGPoint
    let end: CGPoint
    let train: DrawnTrain

    var length: CGFloat { end.x - start.x }
}

private struct DrawnTrain {
    let trainPath: DiagramGeometry.TrainPath
    /// 描く範囲にかかる折れ線
    let polylines: [DiagramGeometry.Polyline]
    let style: ResolvedLineStyle
}

enum TrainLabelVisibility {
    case allTrains
    case emphasizedTrainsOnly
}
