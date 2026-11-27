import DiagramCore

extension Route {
    static let sample: Route = {
        let stations = [
            Station(name: "金山", timeFormat: .arrivalForUp, scale: .major),
            Station(name: "山王", timeFormat: .arrivalAndDeparture),
            Station(name: "名鉄名古屋", timeFormat: .arrivalForDown, scale: .major),
        ]
        let local = TrainType(name: "普通")
        let express = TrainType(
            name: "特別急行",
            shortName: "特急",
            timetableTextColor: .init(red: 255, green: 0, blue: 0),
            diagramLineColor: .init(red: 255, green: 0, blue: 0)
        )
        let time = { (hour: Int, minute: Int) in TrainTime(hour: hour, minute: minute) }
        let downTrains = [
            Train(
                direction: .down,
                trainTypeID: express.id,
                number: "307",
                stationTimes: [
                    stations[0].id: .init(handling: .stop, departure: time(10, 9)),
                    stations[1].id: .init(handling: .pass),
                    stations[2].id: .init(handling: .stop, arrival: time(10, 14)),
                ]
            ),
            Train(
                direction: .down,
                trainTypeID: local.id,
                number: "1093",
                stationTimes: [
                    stations[0].id: .init(handling: .stop, departure: time(10, 11)),
                    stations[1].id: .init(
                        handling: .stop,
                        arrival: time(10, 13),
                        departure: time(10, 13)
                    ),
                    stations[2].id: .init(handling: .stop, arrival: time(10, 16)),
                ]
            ),
        ]
        let upTrains = [
            Train(
                direction: .up,
                trainTypeID: local.id,
                number: "100",
                stationTimes: [
                    stations[2].id: .init(handling: .stop, departure: time(10, 3)),
                    stations[1].id: .init(handling: .pass),
                    stations[0].id: .init(handling: .stop, arrival: time(10, 6)),
                ]
            )
        ]
        return .init(
            name: "名鉄名古屋本線",
            stations: stations,
            trainTypes: [local, express],
            timetables: [
                .init(name: "平日", downTrains: downTrains, upTrains: upTrains)
            ],
            diagramStartTime: time(4, 0) ?? .init(secondsSinceMidnight: 0)
        )
    }()
}
