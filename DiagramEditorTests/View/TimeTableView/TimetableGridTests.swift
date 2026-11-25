import OuDiaKit
import Testing

@testable import DiagramEditor

struct TimetableGridTests {
    private let trainTypes: [TrainType] = [
        .init(
            name: "普通",
            timetableTextColor: .black,
            timetableFontIndex: 0,
            diagramLineColor: .black,
            diagramLineStyle: .solid
        )
    ]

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
        let station = Station(name: "A", timeType: .downArrival, scale: .major)
        let train = Train(
            direction: direction,
            typeIndex: 0,
            schedule: [.init(arrivalStatus: .stop, arrival: "1010", departure: "1011")]
        )

        let grid = TimetableGrid(
            stations: [station],
            trains: [train],
            trainTypes: trainTypes,
            direction: direction
        )

        let times = grid.trainColumns.first?.times
        #expect(times == [expectedTime])
    }

    @Test("上り列車の場合、駅の行と時刻欄の文字列がどちらも終点側の駅から並ぶ")
    func upTrainOrder() {
        let stations: [Station] = [
            .init(name: "A", timeType: .departure, scale: .major),
            .init(name: "B", timeType: .arrivalDeparture, scale: .normal),
            .init(name: "C", timeType: .departure, scale: .major),
        ]
        let train = Train(
            direction: .up,
            typeIndex: 0,
            schedule: [
                .init(arrivalStatus: .stop, departure: "1000"),
                .init(arrivalStatus: .stop, arrival: "1004", departure: "1005"),
                .init(arrivalStatus: .stop, departure: "1010"),
            ]
        )

        let grid = TimetableGrid(
            stations: stations,
            trains: [train],
            trainTypes: trainTypes,
            direction: .up
        )

        let stationNames = grid.stationRows.map(\.name)
        let times = grid.trainColumns.first?.times
        #expect(stationNames == ["C", "B", "A"])
        #expect(times == ["1000", "1004", "1005", "1010"])
    }

    @Test("時刻がない場合は時刻欄の文字列が停車・通過の記号に、駅の時刻データがない場合は運行なしの記号になる")
    func symbols() {
        let stations: [Station] = [
            .init(name: "A", timeType: .arrivalDeparture, scale: .major),
            .init(name: "B", timeType: .departure, scale: .normal),
            .init(name: "C", timeType: .departure, scale: .major),
        ]
        let train = Train(
            direction: .down,
            typeIndex: 0,
            schedule: [
                .init(arrivalStatus: .stop, departure: "1000"),
                .init(arrivalStatus: .pass),
            ]
        )

        let grid = TimetableGrid(
            stations: stations,
            trains: [train],
            trainTypes: trainTypes,
            direction: .down
        )

        let times = grid.trainColumns.first?.times
        #expect(times == ["⚪︎", "1000", "ﾚ", "･･"])
    }
}
