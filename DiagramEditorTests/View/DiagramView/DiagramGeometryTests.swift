import CoreGraphics
import DiagramCore
import Testing

@testable import DiagramEditor

struct DiagramGeometryTests {
    private let stations: [Station] = [
        .init(name: "A", timeFormat: .departure, scale: .major),
        .init(name: "B", timeFormat: .arrivalAndDeparture),
        .init(name: "C", timeFormat: .departure, scale: .major),
    ]
    private let trainType = TrainType(name: "普通")

    @Test("上り列車の場合、線の点が終点側の駅の距離から並び、運行しない駅を飛ばす")
    func upTrainPoints() {
        let train = Train(
            direction: .up,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[2].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[0].id: .init(handling: .stop, arrival: TrainTime(hour: 10, minute: 10)),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [3, 4])
        )

        let points = geometry.trainPaths.first?.polylines.first?.points
        let expectedPoints = [
            CGPoint(x: 600, y: 7),
            CGPoint(x: 610, y: 0),
        ]
        #expect(points == expectedPoints)
    }

    @Test("停車時間が 1 分未満の途中駅にだけ、停車の丸印が付き、列車名が列車番号・列車名・号数をつなげた文字列になる")
    func stopMarksAndLabel() {
        let stations =
            self.stations + [
                .init(name: "D", timeFormat: .departure),
                .init(name: "E", timeFormat: .departure, scale: .major),
            ]
        let time = { (minute: Int) in TrainTime(hour: 10, minute: minute) }
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            number: "5010D",
            name: "スーパー北斗",
            suffixNumber: "16",
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: time(0)),
                stations[1].id: .init(handling: .stop, arrival: time(5), departure: time(5)),
                stations[2].id: .init(handling: .stop, arrival: time(10), departure: time(12)),
                stations[3].id: .init(handling: .pass, departure: time(14)),
                stations[4].id: .init(handling: .stop, arrival: time(20)),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [3, 4, 5, 6])
        )

        let trainPath = geometry.trainPaths.first
        #expect(trainPath?.stopMarks == [CGPoint(x: 605, y: 3)])
        #expect(trainPath?.label == "5010D スーパー北斗 16号")
    }

    struct TrainPathTests {
        @Test("0 時をまたぐ場合、線が 24 時の右端と 0 時の左端にはみ出して 2 本に分かれる")
        func splitAtMidnight() {
            let points = [
                CGPoint(x: 1430, y: 0),
                CGPoint(x: 5, y: 10),
                CGPoint(x: 15, y: 20),
            ]

            let polylines = DiagramGeometry.TrainPath.splitAtMidnight(points)

            let pointsList = polylines.map(\.points)
            let expectedPointsList = [
                [CGPoint(x: 1430, y: 0), CGPoint(x: 1445, y: 10)],
                [CGPoint(x: -10, y: 0), CGPoint(x: 5, y: 10), CGPoint(x: 15, y: 20)],
            ]
            #expect(pointsList == expectedPointsList)
        }
    }
}
