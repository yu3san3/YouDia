import CoreGraphics
import DiagramCore
import Testing

@testable import DiagramEditor

struct DiagramTrainDrawerTests {
    @Test(
        "クリックした位置が線から近い場合はその列車が、遠い場合は nil が選ばれる",
        arguments: [
            (CGPoint(x: 6036, y: 54), true),
            (CGPoint(x: 6003, y: 90), false),
        ]
    )
    func trainID(
        point: CGPoint,
        isTrainExpected: Bool
    ) {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .departure, scale: .major),
            .init(name: "B", timeFormat: .departure, scale: .major),
        ]
        let trainType = TrainType(name: "普通")
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(handling: .stop, arrival: TrainTime(hour: 10, minute: 10)),
            ]
        )
        let drawer = makeDiagramTrainDrawer(
            stations: stations,
            trains: [train],
            trainType: trainType,
            minutesBetweenStations: [10]
        )

        let trainID = drawer.trainID(at: point)

        let expectedTrainID = isTrainExpected ? train.id : nil
        #expect(trainID == expectedTrainID)
    }

    @Test(
        "選択中の列車の駅の点と別の列車の線が重なる位置では、選択中の列車を優先する場合は駅の点が、優先しない場合は別の列車の線が選ばれる",
        arguments: [true, false]
    )
    func hitTargetPreferringSelectedTrain(isSelectedTrainPreferred: Bool) {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .departure, scale: .major),
            .init(name: "B", timeFormat: .departure, scale: .major),
            .init(name: "C", timeFormat: .departure, scale: .major),
        ]
        let trainType = TrainType(name: "普通")
        let selectedTrain = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[1].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 10))
            ]
        )
        let otherTrain = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(handling: .pass),
                stations[2].id: .init(handling: .stop, arrival: TrainTime(hour: 10, minute: 20)),
            ]
        )
        let drawer = makeDiagramTrainDrawer(
            stations: stations,
            trains: [selectedTrain, otherTrain],
            trainType: trainType,
            minutesBetweenStations: [10, 10]
        )
        let preferredTrainIDs: Set<Train.ID> = isSelectedTrainPreferred ? [selectedTrain.id] : []

        let target = drawer.hitTarget(
            at: CGPoint(x: 6100, y: 120),
            preferring: preferredTrainIDs
        )

        let selectedCell = TimetableCell(
            trainID: selectedTrain.id,
            stationID: stations[1].id,
            kind: .departure
        )
        let expectedTarget: DiagramHitTarget =
            isSelectedTrainPreferred ? .cell(selectedCell) : .line(otherTrain.id)
        #expect(target == expectedTarget)
    }

    @Test(
        "優先する列車を渡さずに着時刻の点の上を渡した場合、時刻表に着時刻の行がある駅ならそのセルが、発時刻の行しかない駅なら列車の線が選ばれる",
        arguments: [true, false]
    )
    func hitTargetOnArrivalPointWithoutPreferredTrain(hasArrivalRow: Bool) {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .departure, scale: .major),
            .init(
                name: "B",
                timeFormat: hasArrivalRow ? .arrivalAndDeparture : .departure,
                scale: .major
            ),
        ]
        let trainType = TrainType(name: "普通")
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(handling: .stop, arrival: TrainTime(hour: 10, minute: 10)),
            ]
        )
        let drawer = makeDiagramTrainDrawer(
            stations: stations,
            trains: [train],
            trainType: trainType,
            minutesBetweenStations: [10]
        )

        let target = drawer.hitTarget(
            at: CGPoint(x: 6100, y: 120),
            preferring: []
        )

        let arrivalCell = TimetableCell(
            trainID: train.id,
            stationID: stations[1].id,
            kind: .arrival
        )
        let expectedTarget: DiagramHitTarget =
            hasArrivalRow ? .cell(arrivalCell) : .line(train.id)
        #expect(target == expectedTarget)
    }

    @Test("着時刻と発時刻を持つ駅で発時刻の点の近くを渡した場合、その駅の発時刻のセルが選ばれ、そのセルの点は発時刻の点になる")
    func nearestCellSelectsDeparture() {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .departure, scale: .major),
            .init(name: "B", timeFormat: .arrivalAndDeparture, scale: .major),
        ]
        let trainType = TrainType(name: "普通")
        let train = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                stations[0].id: .init(handling: .stop, departure: TrainTime(hour: 10, minute: 0)),
                stations[1].id: .init(
                    handling: .stop,
                    arrival: TrainTime(hour: 10, minute: 10),
                    departure: TrainTime(hour: 10, minute: 15)
                ),
            ]
        )
        let drawer = makeDiagramTrainDrawer(
            stations: stations,
            trains: [train],
            trainType: trainType,
            minutesBetweenStations: [10]
        )

        let cell = drawer.nearestCell(
            to: CGPoint(x: 6148, y: 120),
            ofTrains: [train.id]
        )

        let expectedCell = TimetableCell(
            trainID: train.id,
            stationID: stations[1].id,
            kind: .departure
        )
        #expect(cell == expectedCell)

        let point = drawer.point(of: expectedCell)
        let expectedPoint = CGPoint(x: 6150, y: 120)
        #expect(point == expectedPoint)
    }

    @Test(
        "線分を渡した場合、入る点が、始点が範囲内なら始点に、外から入るなら範囲の境界との交点に、範囲を通らないなら nil になる",
        arguments: [
            (CGPoint(x: 20, y: 20), CGPoint(x: 80, y: 80), CGPoint?(.init(x: 20, y: 20))),
            (CGPoint(x: -100, y: 0), CGPoint(x: 100, y: 200), CGPoint?(.init(x: 0, y: 100))),
            (CGPoint(x: 200, y: 0), CGPoint(x: 300, y: 100), CGPoint?.none),
        ]
    )
    func entryPoint(
        start: CGPoint,
        end: CGPoint,
        expectedPoint: CGPoint?
    ) {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 100)

        let point = DiagramTrainDrawer.entryPoint(
            ofSegmentFrom: start,
            to: end,
            into: rect
        )

        #expect(point == expectedPoint)
    }

    private func makeDiagramTrainDrawer(
        stations: [Station],
        trains: [Train],
        trainType: TrainType,
        minutesBetweenStations: [Int]
    ) -> DiagramTrainDrawer {
        let geometry = DiagramGeometry(
            stations: stations,
            trains: trains,
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: minutesBetweenStations)
        )
        return DiagramTrainDrawer(
            geometry: geometry,
            coordinates: .init(scale: .init(horizontal: 10, vertical: 10)),
            shownDirections: [.down],
            emphasizedTrainIDs: [],
            labelVisibility: .allTrains
        )
    }
}
