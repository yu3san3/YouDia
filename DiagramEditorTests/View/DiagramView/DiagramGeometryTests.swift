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

    private static func time(_ minute: Int) -> TrainTime? {
        TrainTime(hour: 10, minute: minute)
    }

    @Test("分岐駅を時刻なしで通過する直通列車の場合、経由なしの区間の前後を同じ時刻として、前後の時刻のある駅から割り振った時刻で線を引き、割り振った時刻は選べない")
    func passJunctionWithoutTime() {
        let stations: [Station] = [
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
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(handling: .pass),
                stations[2].id: .init(handling: .notGoThrough),
                stations[3].id: .init(handling: .pass),
                stations[4].id: .init(handling: .stop, arrival: Self.time(10)),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [5, 3, 1, 5])
        )

        let trainPath = geometry.trainPaths.first
        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 0), CGPoint(x: 605, y: 5)],
            [CGPoint(x: 605, y: 9), CGPoint(x: 610, y: 14)],
        ]
        let selectableTimeCounts = trainPath?.visits.map(\.selectableTimes.count)
        #expect(pointsList == expectedPointsList)
        #expect(selectableTimeCounts == [1, 0, 0, 1])
    }

    @Test("上り列車の場合、線の点が終点側の駅の距離から並ぶ")
    func upTrainPoints() {
        let train = Train(
            direction: .up,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[2].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(handling: .pass),
                stations[0].id: .init(handling: .stop, arrival: Self.time(10)),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [5, 5])
        )

        let points = geometry.trainPaths.first?.polylines.first?.points
        let expectedPoints = [
            CGPoint(x: 600, y: 10),
            CGPoint(x: 605, y: 5),
            CGPoint(x: 610, y: 0),
        ]
        #expect(points == expectedPoints)
    }

    @Test(
        "途中の駅が運行なしか経由なしの場合、線がその駅の前後で切れ、間に線を引かない",
        arguments: [
            nil,
            StationTime(handling: .notGoThrough),
        ]
    )
    func gapAtNotRunningStation(middleStationTime: StationTime?) {
        var stationTimes: [Station.ID: StationTime] = [
            stations[0].id: .init(handling: .stop, departure: Self.time(0)),
            stations[2].id: .init(handling: .stop, arrival: Self.time(10)),
        ]
        stationTimes[stations[1].id] = middleStationTime
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: stationTimes
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [3, 4])
        )

        let polylines = geometry.trainPaths.first?.polylines
        #expect(polylines?.isEmpty == true)
    }

    @Test("停車時間が 1 分未満の途中駅にだけ、停車の丸印が付き、列車名が列車番号・列車名・号数をつなげた文字列になる")
    func stopMarksAndLabel() {
        let stations =
            self.stations + [
                .init(name: "D", timeFormat: .departure),
                .init(name: "E", timeFormat: .departure, scale: .major),
            ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            number: "5010D",
            name: "スーパー北斗",
            suffixNumber: "16",
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(
                    handling: .stop,
                    arrival: Self.time(5),
                    departure: Self.time(5)
                ),
                stations[2].id: .init(
                    handling: .stop,
                    arrival: Self.time(10),
                    departure: Self.time(12)
                ),
                stations[3].id: .init(handling: .pass, departure: Self.time(14)),
                stations[4].id: .init(handling: .stop, arrival: Self.time(20)),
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

    @Test("経由なしの駅を挟む場合、線が経由なしの区間の前後で 2 本に分かれ、分岐駅の着だけ・発だけの点に停車の丸印が付かない")
    func splitAtNotGoThrough() {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .departure),
            .init(name: "分岐", timeFormat: .arrivalAndDeparture),
            .init(name: "支線", timeFormat: .arrivalForDown, hasBoundaryLine: true),
            .init(name: "分岐", timeFormat: .arrivalForUp),
            .init(name: "B", timeFormat: .departure),
        ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(handling: .stop, arrival: Self.time(5)),
                stations[2].id: .init(handling: .notGoThrough),
                stations[3].id: .init(handling: .stop, departure: Self.time(6)),
                stations[4].id: .init(handling: .stop, arrival: Self.time(10)),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [5, 3, 1, 4])
        )

        let trainPath = geometry.trainPaths.first
        let pointsList = trainPath?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 600, y: 0), CGPoint(x: 605, y: 5)],
            [CGPoint(x: 606, y: 9), CGPoint(x: 610, y: 13)],
        ]
        #expect(pointsList == expectedPointsList)
        #expect(trainPath?.stopMarks == [])
    }

    @Test("経由なしの駅の前後で駅名が違う場合、経由なしの区間の距離を足して時刻を割り振る")
    func estimateAcrossDifferentStationNames() {
        let stations: [Station] = [
            .init(name: "A"),
            .init(name: "X"),
            .init(name: "B"),
            .init(name: "C"),
        ]
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(handling: .notGoThrough),
                stations[2].id: .init(handling: .pass),
                stations[3].id: .init(handling: .stop, arrival: Self.time(15)),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [5, 5, 5])
        )

        let pointsList = geometry.trainPaths.first?.polylines.map(\.points)
        let expectedPointsList = [
            [CGPoint(x: 610, y: 10), CGPoint(x: 615, y: 15)]
        ]
        #expect(pointsList == expectedPointsList)
    }

    @Test("途中の停車駅に時刻がない場合、割り振った時刻で線を引き、停車の丸印は付けない")
    func timelessStopStation() {
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: Self.time(0)),
                stations[1].id: .init(handling: .stop),
                stations[2].id: .init(handling: .stop, arrival: Self.time(10)),
            ]
        )

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [5, 5])
        )

        let trainPath = geometry.trainPaths.first
        let points = trainPath?.polylines.first?.points
        let expectedPoints = [
            CGPoint(x: 600, y: 0),
            CGPoint(x: 605, y: 5),
            CGPoint(x: 610, y: 10),
        ]
        #expect(points == expectedPoints)
        #expect(trainPath?.stopMarks == [])
    }

    @Test("境界線を持つ駅がある場合、すぐ後ろの駅だけ駅名が線の下に置かれる")
    func labelBelowLineAfterBoundary() {
        let stations: [Station] = [
            .init(name: "A"),
            .init(name: "今津", hasBoundaryLine: true),
            .init(name: "長船"),
            .init(name: "B"),
        ]

        let geometry = DiagramGeometry(
            stations: stations,
            trains: [],
            trainTypes: [],
            spacing: .init(minutesBetweenStations: [3, 1, 4])
        )

        let isLabelBelowLines = geometry.stations.map(\.isLabelBelowLine)
        #expect(isLabelBelowLines == [false, false, true, false])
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
