import DiagramCore
import Testing

struct StationSpacingTests {
    @Test("区間ごとに、上下の全列車のうち日付をまたぐ列車を含めて最も短い所要時間を間隔にし、走る列車が無い区間は路線の既定の駅間幅にする")
    func minimumRunMinutes() throws {
        let stations = (0..<4).map { Station(name: "駅\($0)") }
        let trainType = TrainType(name: "普通")
        let downTrain = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(
                    handling: .stop,
                    arrival: TrainTime(hour: 10, minute: 5),
                    departure: TrainTime(hour: 10, minute: 6)
                ),
            ]
        )
        let midnightUpTrain = Train(
            direction: .up,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[1].id: .init(handling: .stop, departure: TrainTime(hour: 23, minute: 58)),
                stations[0].id: .init(handling: .stop, arrival: TrainTime(hour: 0, minute: 1)),
            ]
        )
        let shortUpTrain = Train(
            direction: .up,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[3].id: .init(handling: .stop, departure: TrainTime(hour: 23, minute: 0)),
                stations[2].id: .init(handling: .stop, arrival: TrainTime(hour: 23, minute: 10)),
            ]
        )
        let route = Route(
            stations: stations,
            trainTypes: [trainType],
            timetables: [
                .init(
                    name: "平日",
                    downTrains: [downTrain],
                    upTrains: [
                        midnightUpTrain,
                        shortUpTrain,
                    ]
                )
            ],
            defaultStationSpacing: .init(minutes: 4)
        )

        let spacing = StationSpacing(route: route)

        #expect(spacing.minutesBetweenStations == [3, 4, 10])
    }

    @Test("発駅が着時刻だけを持つ区間の場合、着時刻から着駅の着時刻までを間隔にする")
    func departureStationWithArrivalOnly() {
        let stations = (0..<2).map { Station(name: "駅\($0)") }
        let trainType = TrainType(name: "普通")
        let downTrain = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, arrival: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(handling: .stop, arrival: TrainTime(hour: 10, minute: 7)),
            ]
        )
        let route = Route(
            stations: stations,
            trainTypes: [trainType],
            timetables: [.init(name: "平日", downTrains: [downTrain])]
        )

        let spacing = StationSpacing(route: route)

        #expect(spacing.minutesBetweenStations == [7])
    }
}
