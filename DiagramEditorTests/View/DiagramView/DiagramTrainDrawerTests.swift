import CoreGraphics
import OuDiaKit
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
            .init(name: "A", timeType: .departure, scale: .major),
            .init(name: "B", timeType: .departure, scale: .major),
        ]
        let train = Train(
            direction: .down,
            typeIndex: 0,
            schedule: [
                .init(arrivalStatus: .stop, departure: "1000"),
                .init(arrivalStatus: .stop, arrival: "1010"),
            ]
        )
        let geometry = DiagramGeometry(
            stations: stations,
            trains: [train],
            trainTypes: [],
            distancesBetweenStations: [10]
        )
        let drawer = DiagramTrainDrawer(
            geometry: geometry,
            coordinates: .init(scale: .init(horizontal: 10, vertical: 10)),
            shownDirections: [.down],
            emphasizedTrainIDs: []
        )

        let trainID = drawer.trainID(at: point)

        let expectedTrainID = isTrainExpected ? train.id : nil
        #expect(trainID == expectedTrainID)
    }
}
