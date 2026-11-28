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
        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [trainType],
            spacing: .init(minutesBetweenStations: [10])
        )
        let drawer = DiagramTrainDrawer(
            geometry: geometry,
            coordinates: .init(scale: .init(horizontal: 10, vertical: 10)),
            shownDirections: [.down],
            emphasizedTrainIDs: [],
            labelVisibility: .allTrains
        )

        let trainID = drawer.trainID(at: point)

        let expectedTrainID = isTrainExpected ? train.id : nil
        #expect(trainID == expectedTrainID)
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
}
