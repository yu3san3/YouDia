import CoreGraphics
import DiagramCore
import SwiftUI

/// ダイアグラムに描く駅と列車の位置。拡大率を掛ける前の値を持つ。
///
/// x 座標は 0 時からの経過分、y 座標は起点駅からの距離 (最短の走行時間) を表す。
struct DiagramGeometry: Sendable {
    static let minutesPerDay: CGFloat = 1440
    private static let secondsPerMinute: CGFloat = 60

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

        self.stations = zip(stations.indices, distances).map { index, distance in
            let station = stations[index]
            return .init(
                id: station.id,
                name: station.name,
                isMajor: station.scale == .major,
                distance: distance,
                isLabelBelowLine: index > 0 && stations[index - 1].hasBoundaryLine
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

    static func minute(of time: TrainTime) -> CGFloat {
        CGFloat(time.secondsSinceMidnight) / secondsPerMinute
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
        let isLabelBelowLine: Bool
    }

    struct LineStyle: Sendable {
        let color: Color
        let dash: [CGFloat]
        let isBold: Bool
    }
}
