import CoreGraphics
import OuDiaKit
import Testing

@testable import DiagramEditor

struct DiagramGeometryTests {
    private let stations: [Station] = [
        .init(name: "A", timeType: .departure, scale: .major),
        .init(name: "B", timeType: .arrivalDeparture, scale: .normal),
        .init(name: "C", timeType: .departure, scale: .major),
    ]

    @Test("駅間距離が駅数 - 1 に満たない場合、足りない区間の距離が 1 になる")
    func missingDistances() {
        let geometry = DiagramGeometry(
            stations: stations,
            trains: [],
            trainTypes: [],
            distancesBetweenStations: [5]
        )

        let distances = geometry.stations.map(\.distance)
        #expect(distances == [0, 5, 6])
    }

    @Test("上り列車の場合、線の点が終点側の駅の距離から並び、運行しない駅を飛ばす")
    func upTrainPoints() {
        let train = Train(
            direction: .up,
            typeIndex: 0,
            schedule: [
                .init(arrivalStatus: .stop, departure: "1000"),
                .init(arrivalStatus: .notOperate),
                .init(arrivalStatus: .stop, arrival: "1010"),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [],
            distancesBetweenStations: [3, 4]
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
        let train = Train(
            direction: .down,
            typeIndex: 0,
            number: "5010D",
            name: "スーパー北斗",
            suffixNumber: "16",
            schedule: [
                .init(arrivalStatus: .stop, departure: "1000"),
                .init(arrivalStatus: .stop, arrival: "1005", departure: "1005"),
                .init(arrivalStatus: .stop, arrival: "1010", departure: "1012"),
                .init(arrivalStatus: .pass, departure: "1014"),
                .init(arrivalStatus: .stop, arrival: "1020"),
            ]
        )
        let stations =
            self.stations + [
                .init(name: "D", timeType: .departure, scale: .normal),
                .init(name: "E", timeType: .departure, scale: .major),
            ]

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [],
            distancesBetweenStations: [3, 4, 5, 6]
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
