import CoreGraphics
import DiagramCore
import Testing

@testable import DiagramEditor

struct DiagramGeometryJunctionTests {
    private let stations: [Station] = [
        .init(name: "A", timeFormat: .departure),
        .init(name: "分岐", timeFormat: .arrivalAndDeparture),
        .init(name: "支線", timeFormat: .arrivalForDown, hasBoundaryLine: true),
        .init(name: "分岐", timeFormat: .arrivalForUp),
        .init(name: "B", timeFormat: .departure),
    ]
    private let trainType = TrainType(name: "普通")
    private let spacing = StationSpacing(minutesBetweenStations: [5, 3, 1, 4])

    private static func time(_ minute: Int) -> TrainTime? {
        TrainTime(hour: 10, minute: minute)
    }

    private func makeTrainPath(
        _ train: Train,
        stations: [Station]? = nil,
        spacing: StationSpacing? = nil
    ) -> DiagramGeometry.TrainPath? {
        let geometry = DiagramGeometry(
            stations: stations ?? self.stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: spacing ?? self.spacing
        )
        return geometry.trainPaths.first
    }

    @Test("分岐駅を時刻なしで通過する直通列車の場合、経由なしの区間の前後を同じ時刻として、前後の時刻のある駅から割り振った時刻で線を引き、割り振った時刻は選べない")
    func passJunctionWithoutTime() {
        let timelessJunctionStations: [Station] = [
            .init(name: "A"),
            .init(name: "分岐"),
            .init(name: "支線", hasBoundaryLine: true),
            .init(name: "分岐"),
            .init(name: "B", timeFormat: .arrivalAndDeparture),
        ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                timelessJunctionStations[0].id: .init(handling: .stop, departure: Self.time(0)),
                timelessJunctionStations[1].id: .init(handling: .pass),
                timelessJunctionStations[2].id: .init(handling: .notGoThrough),
                timelessJunctionStations[3].id: .init(handling: .pass),
                timelessJunctionStations[4].id: .init(handling: .stop, arrival: Self.time(10)),
            ]
        )

        let trainPath = makeTrainPath(
            train,
            stations: timelessJunctionStations,
            spacing: .init(minutesBetweenStations: [5, 3, 1, 5])
        )

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 0), CGPoint(x: 605, y: 5)],
            [CGPoint(x: 605, y: 9), CGPoint(x: 610, y: 14)],
        ]
        let selectableTimeCounts = trainPath?.visits.map(\.selectableTimes.count)
        #expect(pointsList == expectedPointsList)
        #expect(selectableTimeCounts == [1, 0, 0, 1])
    }

    @Test("分岐駅で 1 分以上停車する場合、先の行と後の行の両方に着時刻から発時刻までの横線が引かれ、停車の丸印は付かない")
    func dwellLineAtJunction() {
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(handling: .stop, arrival: Self.time(5)),
                stations[2].id: .init(handling: .notGoThrough),
                stations[3].id: .init(handling: .stop, departure: Self.time(7)),
                stations[4].id: .init(handling: .stop, arrival: Self.time(11)),
            ]
        )

        let trainPath = makeTrainPath(train)

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 0), CGPoint(x: 605, y: 5), CGPoint(x: 607, y: 5)],
            [CGPoint(x: 605, y: 9), CGPoint(x: 607, y: 9), CGPoint(x: 611, y: 13)],
        ]
        #expect(pointsList == expectedPointsList)
        #expect(trainPath?.stopMarks == [])
    }

    @Test("後の行に発時刻がない場合、先の行の横線を後の行の時刻まで延ばさない")
    func noDwellLineWithoutDepartureOnSecondRow() {
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(
                    handling: .stop, arrival: Self.time(5), departure: Self.time(7)),
                stations[2].id: .init(handling: .notGoThrough),
                stations[3].id: .init(handling: .stop, arrival: Self.time(5)),
                stations[4].id: .init(handling: .stop, arrival: Self.time(11)),
            ]
        )

        let trainPath = makeTrainPath(train)

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 0), CGPoint(x: 605, y: 5), CGPoint(x: 607, y: 5)],
            [CGPoint(x: 605, y: 9), CGPoint(x: 611, y: 13)],
        ]
        #expect(pointsList == expectedPointsList)
    }

    @Test("分岐駅で停車時間が 0 分の場合、横線の点は増えず、先の行と後の行の両方に停車の丸印が付く")
    func stopMarksAtJunctionWithoutDwell() {
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(handling: .stop, arrival: Self.time(5)),
                stations[2].id: .init(handling: .notGoThrough),
                stations[3].id: .init(handling: .stop, departure: Self.time(5)),
                stations[4].id: .init(handling: .stop, arrival: Self.time(9)),
            ]
        )

        let trainPath = makeTrainPath(train)

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 0), CGPoint(x: 605, y: 5)],
            [CGPoint(x: 605, y: 9), CGPoint(x: 609, y: 13)],
        ]
        let expectedStopMarks = [CGPoint(x: 605, y: 5), CGPoint(x: 605, y: 9)]
        #expect(pointsList == expectedPointsList)
        #expect(trainPath?.stopMarks == expectedStopMarks)
    }

    @Test("上り列車が分岐駅で停車する場合、ダイヤグラムで下にある分岐駅の行が先の行になり、両方の行に横線が引かれる")
    func dwellLineAtJunctionForUpTrain() {
        let train = Train(
            direction: .up,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[4].id: .init(handling: .stop, departure: Self.time(0)),
                stations[3].id: .init(handling: .stop, arrival: Self.time(4)),
                stations[2].id: .init(handling: .notGoThrough),
                stations[1].id: .init(handling: .stop, departure: Self.time(6)),
                stations[0].id: .init(handling: .stop, arrival: Self.time(11)),
            ]
        )

        let trainPath = makeTrainPath(train)

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 13), CGPoint(x: 604, y: 9), CGPoint(x: 606, y: 9)],
            [CGPoint(x: 604, y: 5), CGPoint(x: 606, y: 5), CGPoint(x: 611, y: 0)],
        ]
        #expect(pointsList == expectedPointsList)
    }

    @Test("分岐駅での停車が 0 時をまたぐ場合、両方の行の横線が 24 時の右端と 0 時の左端に分かれる")
    func dwellLineAtJunctionAcrossMidnight() {
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 23, minute: 54)),
                stations[1].id: .init(handling: .stop, arrival: TrainTime(hour: 23, minute: 59)),
                stations[2].id: .init(handling: .notGoThrough),
                stations[3].id: .init(handling: .stop, departure: TrainTime(hour: 0, minute: 1)),
                stations[4].id: .init(handling: .stop, arrival: TrainTime(hour: 0, minute: 5)),
            ]
        )

        let trainPath = makeTrainPath(train)

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 1434, y: 0), CGPoint(x: 1439, y: 5), CGPoint(x: 1441, y: 5)],
            [CGPoint(x: -1, y: 5), CGPoint(x: 1, y: 5)],
            [CGPoint(x: 1439, y: 9), CGPoint(x: 1441, y: 9)],
            [CGPoint(x: -1, y: 9), CGPoint(x: 1, y: 9), CGPoint(x: 5, y: 13)],
        ]
        #expect(pointsList == expectedPointsList)
    }

    @Test("経由なしの駅の前後で駅名が違う場合、前後の駅を同じ分岐駅とみなさず、横線を引かない")
    func noDwellLineAcrossDifferentStationNames() {
        let differentNameStations: [Station] = [
            .init(name: "A"),
            .init(name: "X"),
            .init(name: "支線", hasBoundaryLine: true),
            .init(name: "Y"),
            .init(name: "B"),
        ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                differentNameStations[0].id: .init(handling: .stop, departure: Self.time(0)),
                differentNameStations[1].id: .init(handling: .stop, arrival: Self.time(5)),
                differentNameStations[2].id: .init(handling: .notGoThrough),
                differentNameStations[3].id: .init(handling: .stop, departure: Self.time(7)),
                differentNameStations[4].id: .init(handling: .stop, arrival: Self.time(11)),
            ]
        )

        let trainPath = makeTrainPath(
            train,
            stations: differentNameStations
        )

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 0), CGPoint(x: 605, y: 5)],
            [CGPoint(x: 607, y: 9), CGPoint(x: 611, y: 13)],
        ]
        #expect(pointsList == expectedPointsList)
    }

    @Test("経由なしの駅の前後で駅名が違う場合、経由なしの区間の距離を足して時刻を割り振る")
    func estimateAcrossDifferentStationNames() {
        let noJunctionStations: [Station] = [
            .init(name: "A"),
            .init(name: "X"),
            .init(name: "B"),
            .init(name: "C"),
        ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                noJunctionStations[0].id: .init(handling: .stop, departure: Self.time(0)),
                noJunctionStations[1].id: .init(handling: .notGoThrough),
                noJunctionStations[2].id: .init(handling: .pass),
                noJunctionStations[3].id: .init(handling: .stop, arrival: Self.time(15)),
            ]
        )

        let trainPath = makeTrainPath(
            train,
            stations: noJunctionStations,
            spacing: .init(minutesBetweenStations: [5, 5, 5])
        )

        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 610, y: 10), CGPoint(x: 615, y: 15)]
        ]
        #expect(pointsList == expectedPointsList)
    }
}
