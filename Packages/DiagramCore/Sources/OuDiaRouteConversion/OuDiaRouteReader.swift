import DiagramCore
import OuDiaFileFormat

struct OuDiaRouteReader {
    private(set) var sourceBlocks = SourceBlocks()

    mutating func route(reading ouDiaRoute: OuDiaRoute) -> Route {
        let stations = ouDiaRoute.stations.map { ouDiaStation in
            let station = Station(ouDiaStation)
            sourceBlocks.stations[station.id] = ouDiaStation
            return station
        }
        let trainTypes = ouDiaRoute.trainTypes.map { ouDiaTrainType in
            let trainType = TrainType(ouDiaTrainType)
            sourceBlocks.trainTypes[trainType.id] = ouDiaTrainType
            return trainType
        }
        let timetables = ouDiaRoute.timetables.map { ouDiaTimetable in
            let timetable = timetable(
                reading: ouDiaTimetable,
                stations: stations,
                trainTypes: trainTypes
            )
            sourceBlocks.timetables[timetable.id] = ouDiaTimetable
            return timetable
        }

        return .init(
            name: ouDiaRoute.name,
            stations: stations,
            trainTypes: trainTypes,
            timetables: timetables,
            diagramStartTime: .init(ouDiaRoute.diagramStartTime),
            defaultStationSpacing: .init(ouDiaValue: ouDiaRoute.defaultDiagramStationSpacing),
            comment: ouDiaRoute.comment
        )
    }

    private mutating func timetable(
        reading ouDiaTimetable: OuDiaTimetable,
        stations: [Station],
        trainTypes: [TrainType]
    ) -> Timetable {
        var timetable = Timetable(name: ouDiaTimetable.name)
        for direction in TrainDirection.allCases {
            let ouDiaTrains =
                switch direction {
                case .down: ouDiaTimetable.downTrains
                case .up: ouDiaTimetable.upTrains
                }
            let orderedStations = Route.stations(stations, inOrderOf: direction)
            let trains = ouDiaTrains.map { ouDiaTrain in
                let train = Self.train(
                    reading: ouDiaTrain,
                    direction: direction,
                    orderedStations: orderedStations,
                    trainTypes: trainTypes
                )
                sourceBlocks.trains[train.id] = ouDiaTrain
                return train
            }
            timetable.setTrains(trains, for: direction)
        }
        return timetable
    }

    /// 種別の番号と駅時刻の数は、`OuDiaRoute` を読み込んだときに範囲内だと確かめてある。
    private static func train(
        reading ouDiaTrain: OuDiaTrain,
        direction: TrainDirection,
        orderedStations: [Station],
        trainTypes: [TrainType]
    ) -> Train {
        var stationTimes: [Station.ID: StationTime] = [:]
        for (station, ouDiaStationTime) in zip(orderedStations, ouDiaTrain.stationTimes) {
            stationTimes[station.id] = ouDiaStationTime.map(StationTime.init)
        }

        return .init(
            direction: direction,
            trainTypeID: trainTypes[ouDiaTrain.trainTypeIndex].id,
            number: ouDiaTrain.number,
            name: ouDiaTrain.name,
            suffixNumber: ouDiaTrain.suffixNumber,
            remark: ouDiaTrain.remark,
            stationTimes: stationTimes
        )
    }
}
