import CoreGraphics
import DiagramCore
import SwiftUI

/// ダイアグラムに描く駅と列車の位置。拡大率を掛ける前の値を持つ。
///
/// x 座標は 0 時からの経過分、y 座標は起点駅からの距離 (最短の走行時間) を表す。
struct DiagramGeometry: Sendable {
    static let minutesPerDay: CGFloat = 1440

    let stations: [StationMark]
    let trainPaths: [TrainPath]
    let lineStyles: [LineStyle]

    var totalDistance: CGFloat {
        stations.last?.distance ?? 0
    }

    init(
        stations: [Station],
        trains: [Train],
        trainTypes: [TrainType],
        spacing: StationSpacing
    ) {
        let distances = spacing.minutesFromFirstStation.map { CGFloat($0) }
        let distanceByStationID = Dictionary(
            uniqueKeysWithValues: zip(stations.map(\.id), distances)
        )
        let typeIndexByID = Dictionary(
            uniqueKeysWithValues: trainTypes.enumerated().map { ($1.id, $0) }
        )

        self.stations = zip(stations, distances).map { station, distance in
            .init(
                id: station.id,
                name: station.name,
                isMajor: station.scale == .major,
                distance: distance
            )
        }
        self.trainPaths = trains.map { train in
            .init(
                train: train,
                orderedStations: Route.stations(stations, inOrderOf: train.direction),
                distanceByStationID: distanceByStationID,
                typeIndex: typeIndexByID[train.trainTypeID] ?? trainTypes.count
            )
        }
        self.lineStyles = trainTypes.map { trainType in
            .init(
                color: Color(trainType.diagramLineColor),
                dash: trainType.diagramLineStyle.dashPattern,
                isBold: trainType.isDiagramLineBold
            )
        }
    }

    static func make(_ input: Input) async -> DiagramGeometry {
        .init(
            stations: input.route.stations,
            trains: input.route.timetable(with: input.timetableID)?.allTrains ?? [],
            trainTypes: input.route.trainTypes,
            spacing: input.spacing ?? StationSpacing(route: input.route)
        )
    }
}

extension DiagramGeometry {
    struct Input: Equatable, Sendable {
        let route: Route
        let timetableID: Timetable.ID
        /// `nil` なら `route` から求める。
        var spacing: StationSpacing?
    }

    struct StationMark: Sendable {
        let id: Station.ID
        let name: String
        let isMajor: Bool
        let distance: CGFloat
    }

    struct TrainPath: Sendable {
        let id: Train.ID
        let direction: TrainDirection
        /// `DiagramGeometry.lineStyles` の番号
        let typeIndex: Int
        /// 列車番号・列車名・号数をつなげた文字列
        let label: String
        let visits: [Visit]
        /// 0 時をまたぐ箇所で分けた折れ線
        let polylines: [Polyline]
        /// 停車時間が 1 分未満の途中駅の位置
        let stopMarks: [CGPoint]

        init(
            train: Train,
            orderedStations: [Station],
            distanceByStationID: [Station.ID: CGFloat],
            typeIndex: Int
        ) {
            let visits = orderedStations.compactMap { station -> Visit? in
                guard
                    let distance = distanceByStationID[station.id],
                    let stationTime = train.stationTimes[station.id]
                else { return nil }

                return .init(
                    stationID: station.id,
                    distance: distance,
                    stationTime: stationTime,
                    kindsInTimetable: station.timeFormat.timeKinds(for: train.direction)
                )
            }
            let points = visits.flatMap { visit in
                visit.minutes.map { CGPoint(x: $0, y: visit.distance) }
            }
            let tripNumber = train.suffixNumber.isEmpty ? "" : "\(train.suffixNumber)号"

            id = train.id
            direction = train.direction
            self.typeIndex = typeIndex
            label = [train.number, train.name, tripNumber]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            self.visits = visits
            polylines = Self.splitAtMidnight(points)
            stopMarks =
                visits
                .dropFirst()
                .dropLast()
                .filter { $0.isStop && Set($0.minutes).count == 1 }
                .compactMap { visit in
                    visit.minutes.first.map { CGPoint(x: $0, y: visit.distance) }
                }
        }

        static func splitAtMidnight(_ points: [CGPoint]) -> [Polyline] {
            guard var previousPoint = points.first else { return [] }

            var polylines: [Polyline] = []
            var currentPoints = [previousPoint]
            for point in points.dropFirst() {
                if point.x < previousPoint.x {
                    currentPoints.append(.init(x: point.x + minutesPerDay, y: point.y))
                    polylines.append(.init(points: currentPoints))
                    currentPoints = [.init(x: previousPoint.x - minutesPerDay, y: previousPoint.y)]
                }
                currentPoints.append(point)
                previousPoint = point
            }
            polylines.append(.init(points: currentPoints))

            return polylines.filter { $0.points.count >= 2 }
        }
    }

    struct Visit: Sendable {
        let stationID: Station.ID
        let distance: CGFloat
        let isStop: Bool
        let times: [Time]

        var minutes: [CGFloat] { times.map(\.minute) }

        /// ダイヤグラム上で選べる時刻
        var selectableTimes: [Time] { times.filter(\.hasTimetableRow) }

        init?(
            stationID: Station.ID,
            distance: CGFloat,
            stationTime: StationTime,
            kindsInTimetable: [StationTime.TimeKind]
        ) {
            let times = [StationTime.TimeKind.arrival, .departure].compactMap { kind in
                stationTime.time(of: kind).map { time in
                    Time(
                        kind: kind,
                        minute: CGFloat(time.secondsSinceMidnight) / 60,
                        hasTimetableRow: kindsInTimetable.contains(kind)
                    )
                }
            }
            let isRunning = stationTime.handling != .notGoThrough
            guard
                isRunning,
                !times.isEmpty
            else { return nil }

            self.stationID = stationID
            self.distance = distance
            self.isStop = stationTime.handling == .stop
            self.times = times
        }

        struct Time: Sendable {
            let kind: StationTime.TimeKind
            let minute: CGFloat
            /// 時刻表に行がなく編集できない時刻は、線を引くのにだけ使う。
            let hasTimetableRow: Bool
        }
    }

    struct Polyline: Sendable {
        let points: [CGPoint]
        let bounds: CGRect

        init(points: [CGPoint]) {
            let xs = points.map(\.x)
            let ys = points.map(\.y)
            let minPoint = CGPoint(x: xs.min() ?? 0, y: ys.min() ?? 0)
            let maxPoint = CGPoint(x: xs.max() ?? 0, y: ys.max() ?? 0)

            self.points = points
            self.bounds = .init(
                x: minPoint.x,
                y: minPoint.y,
                width: maxPoint.x - minPoint.x,
                height: maxPoint.y - minPoint.y
            )
        }
    }

    struct LineStyle: Sendable {
        let color: Color
        let dash: [CGFloat]
        let isBold: Bool
    }
}
