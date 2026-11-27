import CoreGraphics
import DiagramCore
import SwiftUI

/// 同じ駅に同時に停車する列車の線が隠れないよう、停車中の横線を長い順に描いてから、走行中の線を描く。
struct DiagramTrainDrawer {
    private enum Const {
        static let lineWidth: CGFloat = 1
        static let emphasizedLineWidth: CGFloat = 2.5
        static let boldLineWidthScale: CGFloat = 2
        static let minimumContrastRatio: Float = 4.5
        static let stopMarkRadius: CGFloat = 2.5
        static let labelFontSize: CGFloat = 11
        static let labelOffset = CGPoint(x: 4, y: -3)
        static let hitTolerance: CGFloat = 5
        static let stationHitTolerance: CGFloat = 6
        /// 1 分あたりの横幅がこれより狭いと、丸印と列車名が重なって読めず、描く時間も長くなるため描かない。
        static let minimumHorizontalScaleForDetails: CGFloat = 4
    }

    private let geometry: DiagramGeometry
    private let coordinates: DiagramCoordinates
    private let shownDirections: Set<TrainDirection>
    private let emphasizedTrainIDs: Set<Train.ID>
    private let labelRenderer: CanvasTextRenderer
    private let emphasizedLabelRenderer: CanvasTextRenderer
    /// 0 時をまたぐ丸印と列車名を、隣の日の周にも描くための横のずらし幅。
    ///
    /// 線は `DiagramGeometry` が分単位で隣の日の分を作るが、丸印と列車名は大きさが点単位で、拡大率によって 0 時をまたぐかが変わるため、描くときにずらす。
    private let dayShifts: [CGFloat]

    init(
        geometry: DiagramGeometry,
        coordinates: DiagramCoordinates,
        shownDirections: Set<TrainDirection>,
        emphasizedTrainIDs: Set<Train.ID>
    ) {
        self.geometry = geometry
        self.coordinates = coordinates
        self.shownDirections = shownDirections
        self.emphasizedTrainIDs = emphasizedTrainIDs
        self.labelRenderer = .init(fontSize: Const.labelFontSize)
        self.emphasizedLabelRenderer = .init(
            fontSize: Const.labelFontSize,
            fontType: .emphasizedSystem
        )
        self.dayShifts = [-coordinates.dayWidth, 0, coordinates.dayWidth]
    }

    func draw(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let background = FrozenHeaderCanvas.backgroundColor.resolve(in: environment)
        let styles = geometry.lineStyles.map { style in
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
        let style = { (trainPath: DiagramGeometry.TrainPath) in
            styles.indices.contains(trainPath.typeIndex)
                ? styles[trainPath.typeIndex] : unknownTypeStyle
        }
        let trains = visibleTrains(in: visibleRect).map { trainPath, polylines in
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
        let shownTrainPaths = geometry.trainPaths.filter { shownDirections.contains($0.direction) }
        let showsLabels = coordinates.scale.horizontal >= Const.minimumHorizontalScaleForDetails
        for trainPath in shownTrainPaths
        where showsLabels && !emphasizedTrainIDs.contains(trainPath.id) {
            drawLabel(
                of: trainPath,
                color: style(trainPath).color,
                renderer: labelRenderer,
                in: visibleRect,
                context: context
            )
        }

        let emphasizedTrains = trains.filter { emphasizedTrainIDs.contains($0.trainPath.id) }
        drawDwells(
            of: emphasizedTrains,
            lineWidth: Const.emphasizedLineWidth,
            context: context
        )
        drawRuns(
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
        for trainPath in shownTrainPaths where emphasizedTrainIDs.contains(trainPath.id) {
            drawLabel(
                of: trainPath,
                color: style(trainPath).color,
                renderer: emphasizedLabelRenderer,
                in: visibleRect,
                context: context
            )
        }
    }

    /// `point` は本体の座標。線から `Const.hitTolerance` 以内にある列車のうち、最も近いものを返す。
    func trainID(at point: CGPoint) -> Train.ID? {
        let searchRect = CGRect(origin: point, size: .zero)
            .insetBy(dx: -Const.hitTolerance, dy: -Const.hitTolerance)
        let candidates = visibleTrains(in: searchRect).compactMap { trainPath, polylines in
            let distances = polylines.flatMap { polyline in
                let points = polyline.points.map(coordinates.point)
                return zip(points, points.dropFirst()).map { start, end in
                    Self.distance(from: point, toSegmentFrom: start, to: end)
                }
            }
            return distances.min().map { (id: trainPath.id, distance: $0) }
        }

        return
            candidates
            .filter { $0.distance <= Const.hitTolerance }
            .min { $0.distance < $1.distance }?
            .id
    }

    /// `point` は本体の座標。
    func hitTarget(at point: CGPoint) -> DiagramHitTarget? {
        let trainID = trainID(at: point)
        let trainPath = geometry.trainPaths.first { $0.id == trainID }
        guard
            let trainID,
            let trainPath
        else { return nil }

        let stationDistances = trainPath.visits.flatMap { visit in
            visit.minutes.flatMap { minute in
                let stationPoint = coordinates.point(CGPoint(x: minute, y: visit.distance))
                return dayShifts.map { shift in
                    (
                        stationID: visit.stationID,
                        distance: hypot(stationPoint.x + shift - point.x, stationPoint.y - point.y)
                    )
                }
            }
        }
        let nearestStation = stationDistances.min { $0.distance < $1.distance }
        let isOnStation = nearestStation.map { $0.distance <= Const.stationHitTolerance } ?? false

        return .init(
            trainID: trainID,
            stationID: isOnStation ? nearestStation?.stationID : nil
        )
    }

    /// 表示する向きの列車と、そのうち `rect` にかかる折れ線
    private func visibleTrains(in rect: CGRect) -> [(
        DiagramGeometry.TrainPath, [DiagramGeometry.Polyline]
    )] {
        geometry.trainPaths
            .filter { shownDirections.contains($0.direction) }
            .compactMap { trainPath in
                let polylines = trainPath.polylines.filter { polyline in
                    coordinates.rect(polyline.bounds)
                        .insetBy(dx: -Const.emphasizedLineWidth, dy: -Const.emphasizedLineWidth)
                        .intersects(rect)
                }
                guard !polylines.isEmpty else { return nil }

                return (trainPath, polylines)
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
                let points = polyline.points.map(coordinates.point)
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
                let points = polyline.points.map(coordinates.point)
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
            for center in trainsOfType.flatMap(\.trainPath.stopMarks).map(coordinates.point) {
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
        renderer: CanvasTextRenderer,
        in visibleRect: CGRect,
        context: CGContext
    ) {
        let label = trainPath.label
        guard
            !label.isEmpty,
            let firstPolyline = trainPath.polylines.first
        else { return }

        let maxLabelReach = CGFloat(label.count + 1) * Const.labelFontSize
        let roughLabelBounds = coordinates.rect(firstPolyline.bounds)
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

        let scaledPoints = firstPolyline.points.map(coordinates.point)
        let firstRun = zip(scaledPoints, scaledPoints.dropFirst()).first { $0.y != $1.y }
        guard let (start, end) = firstRun else { return }

        let reach = renderer.width(of: label) + Const.labelFontSize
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
            renderer.draw(
                label,
                baselineOrigin: Const.labelOffset,
                color: color,
                context: context
            )
            context.restoreGState()
        }
    }

    private static func distance(
        from point: CGPoint,
        toSegmentFrom start: CGPoint,
        to end: CGPoint
    ) -> CGFloat {
        let segment = CGVector(dx: end.x - start.x, dy: end.y - start.y)
        let lengthSquared = segment.dx * segment.dx + segment.dy * segment.dy
        let progress =
            lengthSquared > 0
            ? ((point.x - start.x) * segment.dx + (point.y - start.y) * segment.dy) / lengthSquared
            : 0
        let clampedProgress = min(max(progress, 0), 1)
        let nearest = CGPoint(
            x: start.x + segment.dx * clampedProgress,
            y: start.y + segment.dy * clampedProgress
        )
        return hypot(point.x - nearest.x, point.y - nearest.y)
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

/// ダイヤグラムでつかんだもの。`stationID` が `nil` なら線の途中をつかんでいる。
struct DiagramHitTarget: Equatable {
    let trainID: Train.ID
    let stationID: Station.ID?
}
