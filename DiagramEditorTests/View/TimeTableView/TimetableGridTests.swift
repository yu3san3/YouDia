import DiagramCore
import Testing

@testable import DiagramEditor

struct TimetableGridTests {
    private let trainType = TrainType(name: "普通")

    @Test(
        "下り着の駅の場合、時刻欄の文字列が下り列車では着時刻に、上り列車では発時刻になる",
        arguments: [
            (TrainDirection.down, "1010"),
            (TrainDirection.up, "1011"),
        ]
    )
    func downArrivalStation(
        direction: TrainDirection,
        expectedTime: String
    ) {
        let station = Station(name: "A", timeFormat: .arrivalForDown, scale: .major)
        let train = Train(
            direction: direction,
            trainTypeID: trainType.id,
            stationTimes: [
                station.id: .init(
                    handling: .stop,
                    arrival: TrainTime(hour: 10, minute: 10),
                    departure: TrainTime(hour: 10, minute: 11)
                )
            ]
        )

        let grid = TimetableGrid(
            stations: [station],
            trains: [train],
            trainTypes: [trainType],
            direction: direction
        )

        let times = grid.trainColumns.first?.times
        #expect(times == [expectedTime])
    }

    @Test("上り列車の場合、駅の行と時刻欄の文字列がどちらも終点側の駅から並ぶ")
    func upTrainOrder() {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .departure, scale: .major),
            .init(name: "B", timeFormat: .arrivalAndDeparture),
            .init(name: "C", timeFormat: .departure, scale: .major),
        ]
        let train = Train(
            direction: .up,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[2].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(
                    handling: .stop,
                    arrival: TrainTime(hour: 10, minute: 4),
                    departure: TrainTime(hour: 10, minute: 5)
                ),
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 10)),
            ]
        )

        let grid = TimetableGrid(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            direction: .up
        )

        let stationNames = grid.stationRows.map(\.name)
        let times = grid.trainColumns.first?.times
        #expect(stationNames == ["C", "B", "A"])
        #expect(times == ["1000", "1004", "1005", "1010"])
    }

    @Test(
        "時刻がない場合、途中駅の時刻欄の文字列が停車・通過の記号に、始発駅の着・終着駅の発と駅の時刻データがない欄が運行なしの記号になる"
    )
    func symbols() {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .arrivalAndDeparture, scale: .major),
            .init(name: "B", timeFormat: .departure),
            .init(name: "C", timeFormat: .departure),
            .init(name: "D", timeFormat: .arrivalAndDeparture, scale: .major),
            .init(name: "E", timeFormat: .departure, scale: .major),
        ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(handling: .pass),
                stations[2].id: .init(handling: .stop),
                stations[3].id: .init(handling: .stop, arrival: TrainTime(hour: 10, minute: 10)),
            ]
        )

        let grid = TimetableGrid(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            direction: .down
        )

        let times = grid.trainColumns.first?.times
        #expect(times == ["･･", "1000", "ﾚ", "⚪︎", "1010", "･･", "･･"])
    }

    @Test("終着駅を時刻なしで通過する場合、終着駅の発の欄の文字列が通過の記号になる")
    func passingTerminal() {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .departure, scale: .major),
            .init(name: "B", timeFormat: .arrivalAndDeparture, scale: .major),
        ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(handling: .pass),
            ]
        )

        let grid = TimetableGrid(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            direction: .down
        )

        let times = grid.trainColumns.first?.times
        #expect(times == ["1000", "ﾚ", "ﾚ"])
    }
}
