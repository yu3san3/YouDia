import CoreGraphics
import DiagramCore
import Testing

@testable import DiagramEditor

struct TimetableCanvasContentTests {
    struct Case: Sendable {
        var point: CGPoint
        var expectedColumnIndex: Int
        var expectedStationIndex: Int
        var expectedKind: StationTime.TimeKind
    }

    @Test(
        "表の外や備考欄の点の場合、最も近いセルを返す",
        arguments: [
            Case(
                point: .init(x: -10, y: -10),
                expectedColumnIndex: 0,
                expectedStationIndex: 0,
                expectedKind: .departure
            ),
            Case(
                point: .init(x: 50, y: 100),
                expectedColumnIndex: 1,
                expectedStationIndex: 1,
                expectedKind: .departure
            ),
            Case(
                point: .init(x: 500, y: 500),
                expectedColumnIndex: 1,
                expectedStationIndex: 1,
                expectedKind: .departure
            ),
        ]
    )
    func nearestCell(testCase: Case) {
        let trainType = TrainType(name: "普通")
        let stations: [Station] = [
            .init(
                name: "A",
                timeFormat: .departure,
                scale: .major
            ),
            .init(
                name: "B",
                timeFormat: .arrivalAndDeparture,
                scale: .major
            ),
        ]
        let trains = (0..<2).map { _ in
            Train(
                direction: .down,
                trainTypeID: trainType.id,
                stationTimes: [:]
            )
        }
        let content = TimetableCanvasContent(
            grid: .init(
                stations: stations,
                trains: trains,
                trainTypes: [trainType],
                direction: .down
            )
        )

        let cell = content.nearestCell(to: testCase.point)

        let expectedCell = TimetableCell(
            trainID: trains[testCase.expectedColumnIndex].id,
            stationID: stations[testCase.expectedStationIndex].id,
            kind: testCase.expectedKind
        )
        #expect(cell == expectedCell)
    }

    @Test(
        "列見出しの点の場合は点を含む段を返し、列見出しの外の点の場合は nil を返す",
        arguments: [
            (CGFloat(0), TimetableCanvasContent.TrainHeaderRow?.some(.number)),
            (19.9, .number),
            (20, .trainType),
            (39.9, .trainType),
            (40, .name),
            (149.9, .name),
            (150, nil),
        ]
    )
    func trainHeaderRow(
        y: CGFloat,
        expectedRow: TimetableCanvasContent.TrainHeaderRow?
    ) {
        let content = TimetableCanvasContent(
            grid: .init(
                stations: [],
                trains: [],
                trainTypes: [],
                direction: .down
            )
        )

        let row = content.trainHeaderRow(atY: y)

        #expect(row == expectedRow)
    }
}
