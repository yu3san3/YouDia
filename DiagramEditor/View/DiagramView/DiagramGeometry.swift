import CoreGraphics
import OuDiaKit
import SwiftUI

/// ダイアグラムに描く駅と列車の位置。拡大率を掛ける前の値を持つ。
///
/// x 座標は 0 時からの経過分、y 座標は起点駅からの距離 (最短の走行時間) を表す。
struct DiagramGeometry: Sendable {
    static let minutesPerDay: CGFloat = 1440

    let stations: [StationMark]
    let trainPaths: [TrainPath]
    /// 列車種別の番号ごとの線の見た目
    let lineStyles: [LineStyle]

    var totalDistance: CGFloat {
        stations.last?.distance ?? 0
    }

    /// `distancesBetweenStations` の要素数が駅数 - 1 に満たない場合、足りない区間の距離を 1 として扱う。
    init(
        stations: [Station],
        trains: [Train],
        trainTypes: [TrainType],
        distancesBetweenStations: [Int]
    ) {
        let sectionCount = max(0, stations.count - 1)
        let paddedDistances = (0..<sectionCount).map { index in
            distancesBetweenStations.indices.contains(index) ? distancesBetweenStations[index] : 1
        }
        let distancesFromBaseStation = RouteDistancesCalculator.convertToDistancesFromBaseStation(
            from: paddedDistances
        )
        .prefix(stations.count)
        .map { CGFloat($0) }

        self.stations = zip(stations, distancesFromBaseStation).map { station, distance in
            .init(
                name: station.name,
                distance: distance
            )
        }
        self.trainPaths = trains.map { train in
            .init(
                train: train,
                distancesFromBaseStation: distancesFromBaseStation
            )
        }
        self.lineStyles = trainTypes.map { trainType in
            .init(
                color: trainType.diagramLineColor,
                dash: trainType.diagramLineStyle.dash
            )
        }
    }

    /// 路線の全ダイヤから駅間の距離を求め、`input.timetable` の列車の位置を計算する。
    static func make(_ input: Input) async -> DiagramGeometry {
        let distancesBetweenStations =
            await RouteDistancesCalculator.calculateDistancesBetweenStations(
                for: input.route.timetables
            )

        return .init(
            stations: input.route.stations,
            trains: input.timetable.down.trains + input.timetable.up.trains,
            trainTypes: input.route.trainTypes,
            distancesBetweenStations: distancesBetweenStations
        )
    }
}

extension DiagramGeometry {
    struct Input: Equatable, Sendable {
        let route: Route
        let timetable: Timetable
    }

    struct StationMark: Sendable {
        let name: String
        let distance: CGFloat
    }

    struct TrainPath: Sendable {
        let id: Train.ID
        let direction: TrainDirection
        /// `DiagramGeometry.lineStyles` の番号
        let typeIndex: Int
        /// 列車番号・列車名・号数をつなげた文字列
        let label: String
        /// 0 時をまたぐ箇所で分けた折れ線
        let polylines: [Polyline]
        /// 停車時間が 1 分未満の途中駅の位置
        let stopMarks: [CGPoint]

        init(
            train: Train,
            distancesFromBaseStation: [CGFloat]
        ) {
            let distances = distancesFromBaseStation.reversed(shouldReverse: train.direction == .up)
            let timedVisits = zip(distances, train.schedule).compactMap { distance, scheduleEntry in
                TimedVisit(
                    distance: distance,
                    scheduleEntry: scheduleEntry
                )
            }
            let points = timedVisits.flatMap { visit in
                visit.minutes.map { CGPoint(x: CGFloat($0), y: visit.distance) }
            }
            let tripNumber = train.suffixNumber.map { "\($0)号" }

            id = train.id
            direction = train.direction
            typeIndex = train.typeIndex
            label = [train.number, train.name, tripNumber]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            polylines = Self.splitAtMidnight(points)
            stopMarks =
                timedVisits
                .dropFirst()
                .dropLast()
                .filter { $0.isStop && Set($0.minutes).count == 1 }
                .compactMap { visit in
                    visit.minutes.first.map { CGPoint(x: CGFloat($0), y: visit.distance) }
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

    private struct TimedVisit {
        let distance: CGFloat
        let isStop: Bool
        /// 着時刻と発時刻のうち、記録されたもの
        let minutes: [Int]

        init?(
            distance: CGFloat,
            scheduleEntry: ScheduleEntry
        ) {
            let isRunning =
                scheduleEntry.arrivalStatus == .stop || scheduleEntry.arrivalStatus == .pass
            let minutes = [scheduleEntry.$arrival, scheduleEntry.$departure].compactMap(
                \.minutesFromMidnight)
            guard isRunning, !minutes.isEmpty else { return nil }

            self.distance = distance
            self.isStop = scheduleEntry.arrivalStatus == .stop
            self.minutes = minutes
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
    }
}
