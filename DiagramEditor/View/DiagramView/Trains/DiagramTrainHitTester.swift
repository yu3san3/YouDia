import CoreGraphics
import DiagramCore

struct DiagramTrainHitTester {
    private enum Const {
        static let hitTolerance: CGFloat = 5
        static let stationHitTolerance: CGFloat = 6
    }

    private let trainPlacement: DiagramTrainPlacement

    init(trainPlacement: DiagramTrainPlacement) {
        self.trainPlacement = trainPlacement
    }

    /// 線から `Const.hitTolerance` 以内にある列車のうち、最も近いものを返す。
    func trainID(at point: CGPoint) -> Train.ID? {
        let searchRect = CGRect(origin: point, size: .zero)
            .insetBy(dx: -Const.hitTolerance, dy: -Const.hitTolerance)
        let visibleTrains = trainPlacement.visibleTrains(
            in: searchRect,
            margin: DiagramTrainDrawer.maximumLineWidth
        )
        let candidates = visibleTrains.compactMap { trainPath, polylines in
            let distances = polylines.flatMap { polyline in
                let points = polyline.points.map(trainPlacement.coordinates.point(fromGeometry:))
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

    func hitTarget(
        at point: CGPoint,
        preferring preferredTrainIDs: Set<Train.ID>
    ) -> DiagramHitTarget? {
        let preferredCellDistance = nearestCellDistance(
            to: point,
            among: trainPlacement.trainPaths(of: preferredTrainIDs)
        )
        let preferredCell = preferredCellDistance.flatMap { cellDistance in
            cellDistance.distance <= Const.stationHitTolerance ? cellDistance.cell : nil
        }
        if let preferredCell {
            return .cell(preferredCell)
        }

        let trainID = trainID(at: point)
        let trainPath = trainPlacement.trainPaths.first { $0.id == trainID }
        guard
            let trainID,
            let trainPath
        else { return nil }

        let lineCellDistance = nearestCellDistance(
            to: point,
            among: [trainPath]
        )
        guard
            let lineCellDistance,
            lineCellDistance.distance <= Const.stationHitTolerance
        else { return .line(trainID) }

        return .cell(lineCellDistance.cell)
    }

    func point(of cell: TimetableCell) -> CGPoint? {
        let trainPath = trainPlacement.trainPaths(of: [cell.trainID]).first
        let visit = trainPath?.visits.first { $0.stationID == cell.stationID }
        let time = visit?.selectableTimes.first { $0.kind == cell.kind }
        guard
            let visit,
            let time
        else { return nil }

        return trainPlacement.coordinates.point(
            fromGeometry: .init(
                x: time.minute,
                y: visit.distance
            )
        )
    }

    func nearestCell(
        to point: CGPoint,
        ofTrains trainIDs: Set<Train.ID>
    ) -> TimetableCell? {
        nearestCellDistance(
            to: point,
            among: trainPlacement.trainPaths(of: trainIDs)
        )?.cell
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

    private func nearestCellDistance(
        to point: CGPoint,
        among trainPaths: [DiagramGeometry.TrainPath]
    ) -> (cell: TimetableCell, distance: CGFloat)? {
        let cellDistances = trainPaths.flatMap { trainPath in
            trainPath.visits.flatMap { visit in
                visit.selectableTimes.flatMap { time in
                    let stationPoint = trainPlacement.coordinates.point(
                        fromGeometry: .init(
                            x: time.minute,
                            y: visit.distance
                        )
                    )
                    return trainPlacement.dayShifts.map { shift in
                        (
                            cell: TimetableCell(
                                trainID: trainPath.id,
                                stationID: visit.stationID,
                                kind: time.kind
                            ),
                            distance: hypot(
                                stationPoint.x + shift - point.x,
                                stationPoint.y - point.y
                            )
                        )
                    }
                }
            }
        }
        return cellDistances.min { $0.distance < $1.distance }
    }
}

enum DiagramHitTarget: Equatable {
    case line(Train.ID)
    case cell(TimetableCell)

    var trainID: Train.ID {
        switch self {
        case let .line(trainID): trainID
        case let .cell(cell): cell.trainID
        }
    }

    var cell: TimetableCell? {
        switch self {
        case .line: nil
        case let .cell(cell): cell
        }
    }
}
