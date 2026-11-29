import DiagramCore
import Foundation

func time(_ text: String) -> TrainTime {
    let parts = text.split(separator: ":").compactMap { Int($0) }
    guard
        parts.count == 2,
        let time = TrainTime(hour: parts[0], minute: parts[1])
    else { preconditionFailure("時刻の形式が不正: \(text)") }

    return time
}

enum StationSpec {
    case stop(arrival: String? = nil, departure: String? = nil)
    case pass
    case notGoThrough
    case notOperated

    var stationTime: StationTime? {
        switch self {
        case let .stop(arrival, departure):
            .init(handling: .stop, arrival: arrival.map(time), departure: departure.map(time))
        case .pass: .init(handling: .pass)
        case .notGoThrough: .init(handling: .notGoThrough)
        case .notOperated: nil
        }
    }
}

struct TrainSpec {
    var direction: TrainDirection = .down
    var number: String = ""
    var trainTypeIndex: Int = 0
    var times: [StationSpec]
}

struct RouteFixture {
    var route: Route
    let timetableID: Timetable.ID
    let stationIDs: [Station.ID]
    let trainIDs: [Train.ID]

    var trainID: Train.ID { trainIDs[0] }

    static func make(
        stationCount: Int = 4,
        trainTypeNames: [String] = ["普通"],
        diagramStartTime: TrainTime = .init(secondsSinceMidnight: 0),
        trains trainSpecs: [TrainSpec]
    ) -> RouteFixture {
        let stations = (0..<stationCount).map { Station(name: "駅\($0)") }
        let trainTypes = trainTypeNames.map { TrainType(name: $0) }
        let trains = trainSpecs.map { spec in
            let orderedStations = Route.stations(stations, inOrderOf: spec.direction)
            let stationTimes = zip(orderedStations, spec.times).compactMap { station, stationSpec in
                stationSpec.stationTime.map { (station.id, $0) }
            }
            return Train(
                direction: spec.direction,
                trainTypeID: trainTypes[spec.trainTypeIndex].id,
                number: spec.number,
                stationTimes: Dictionary(uniqueKeysWithValues: stationTimes)
            )
        }
        let timetable = Timetable(
            name: "平日",
            downTrains: trains.filter { $0.direction == .down },
            upTrains: trains.filter { $0.direction == .up }
        )
        let route = Route(
            stations: stations,
            trainTypes: trainTypes,
            timetables: [timetable],
            diagramStartTime: diagramStartTime
        )
        return RouteFixture(
            route: route,
            timetableID: timetable.id,
            stationIDs: stations.map(\.id),
            trainIDs: trains.map(\.id)
        )
    }

    static func makeStoppingEverywhere(
        stationCount: Int = 4,
        direction: TrainDirection = .down
    ) -> RouteFixture {
        let times = (0..<stationCount).map { index in
            StationSpec.stop(
                arrival: "10:\(String(format: "%02d", index * 10))",
                departure: "10:\(String(format: "%02d", index * 10 + 1))"
            )
        }
        return make(
            stationCount: stationCount,
            trains: [.init(direction: direction, times: times)]
        )
    }

    func orderedStationIDs(of direction: TrainDirection) -> [Station.ID] {
        Route.stations(route.stations, inOrderOf: direction).map(\.id)
    }

    func train(with trainID: Train.ID) -> Train {
        guard let train = route.timetables[0].train(with: trainID) else {
            preconditionFailure("列車が無い")
        }
        return train
    }

    func stationTimes(ofTrain trainID: Train.ID) -> [StationTime?] {
        let target = train(with: trainID)
        return orderedStationIDs(of: target.direction).map { target.stationTimes[$0] }
    }
}

extension [StationSpec] {
    var stationTimes: [StationTime?] { map(\.stationTime) }
}
