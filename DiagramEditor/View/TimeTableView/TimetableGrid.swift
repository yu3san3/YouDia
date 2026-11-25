import OuDiaKit

/// 時刻表の各セルに表示する文字列。列車の向きに合わせて駅を並べた順に持つ。
struct TimetableGrid: Sendable {
    let stationRows: [StationRow]
    let trainColumns: [TrainColumn]

    var timeRowCount: Int {
        stationRows.reduce(0) { $0 + $1.timeKinds.count }
    }

    init(
        stations: [Station],
        trains: [Train],
        trainTypes: [TrainType],
        direction: TrainDirection
    ) {
        let orderedStations = stations.reversed(shouldReverse: direction == .up)
        let stationRows = orderedStations.map { station in
            StationRow(
                name: station.name,
                timeKinds: TimeKind.kinds(
                    for: station.timeType,
                    direction: direction
                )
            )
        }

        self.stationRows = stationRows
        self.trainColumns = trains.map { train in
            let trainType =
                trainTypes.indices.contains(train.typeIndex) ? trainTypes[train.typeIndex] : nil
            let times = stationRows.enumerated().flatMap { index, stationRow in
                let scheduleEntry =
                    train.schedule.indices.contains(index) ? train.schedule[index] : nil
                return stationRow.timeKinds.map { timeKind in
                    timeKind.timetableText(of: scheduleEntry)
                }
            }

            return .init(
                number: train.number ?? "",
                typeShortName: trainType?.shortName ?? "",
                name: train.name ?? "",
                times: times,
                remark: train.remark ?? ""
            )
        }
    }
}

extension TimetableGrid {
    struct Input: Equatable, Sendable {
        let stations: [Station]
        let trains: [Train]
        let trainTypes: [TrainType]
        let direction: TrainDirection
    }

    static func make(_ input: Input) async -> TimetableGrid {
        .init(
            stations: input.stations,
            trains: input.trains,
            trainTypes: input.trainTypes,
            direction: input.direction
        )
    }

    struct StationRow: Sendable {
        let name: String
        /// 駅の行を上から順に分けた、着時刻と発時刻の行
        let timeKinds: [TimeKind]
    }

    struct TrainColumn: Sendable {
        let number: String
        let typeShortName: String
        let name: String
        /// `TimetableGrid.stationRows` の `timeKinds` を上から順に並べた行ごとの文字列
        let times: [String]
        let remark: String
    }

    enum TimeKind: Sendable {
        case arrival
        case departure

        var label: String {
            switch self {
            case .arrival: String(localized: "Arr")
            case .departure: String(localized: "Dep")
            }
        }

        static func kinds(
            for timeType: StationTimeType,
            direction: TrainDirection
        ) -> [TimeKind] {
            switch timeType {
            case .departure: [.departure]
            case .arrivalDeparture: [.arrival, .departure]
            case .downArrival: [direction == .down ? .arrival : .departure]
            case .upArrival: [direction == .up ? .arrival : .departure]
            }
        }

        /// 時刻がなければ、停車・通過などの記号を返す。駅の時刻データがない列車は運行なしとして扱う。
        func timetableText(of scheduleEntry: ScheduleEntry?) -> String {
            guard let scheduleEntry else { return Self.text(of: .notOperate) }

            let time =
                switch self {
                case .arrival: scheduleEntry.arrival
                case .departure: scheduleEntry.departure
                }
            return time ?? Self.text(of: scheduleEntry.arrivalStatus)
        }

        private static func text(of arrivalStatus: ArrivalStatus) -> String {
            switch arrivalStatus {
            case .notOperate: "･･"
            case .stop: "⚪︎"
            case .pass: "ﾚ"
            case .notGoThrough: "||"
            }
        }
    }
}
