import DiagramCore
import Testing

@testable import DiagramEditor

struct TimetableCellOrderTests {
    private static let trainIDs: [Train.ID] = (0..<4).map { _ in .init() }
    private static let stations: [Station] = [
        .init(name: "A", timeFormat: .departure),
        .init(name: "B", timeFormat: .arrivalAndDeparture),
        .init(name: "C", timeFormat: .departure),
    ]
    private static let order = TimetableCellOrder(
        stations: stations,
        trainIDs: trainIDs,
        direction: .down
    )

    private static func cell(
        trainIndex: Int,
        rowIndex: Int
    ) -> TimetableCell {
        let row = order.rows[rowIndex]
        return .init(
            trainID: trainIDs[trainIndex],
            stationID: row.stationID,
            kind: row.kind
        )
    }

    @Test(
        "先頭のセルを求めた場合、列車の向きで最初に通る駅の、最初に並ぶ時刻の種類のセルになる",
        arguments: [
            (TrainDirection.down, 0, StationTime.TimeKind.arrival),
            (TrainDirection.up, 1, StationTime.TimeKind.departure),
        ]
    )
    func firstCell(
        direction: TrainDirection,
        expectedStationIndex: Int,
        expectedKind: StationTime.TimeKind
    ) {
        let stations: [Station] = [
            .init(name: "A", timeFormat: .arrivalAndDeparture),
            .init(name: "B", timeFormat: .departure),
        ]
        let trainID = Train.ID()
        let order = TimetableCellOrder(
            stations: stations,
            trainIDs: [trainID],
            direction: direction
        )

        let cell = order.firstCell(of: trainID)

        let expected = TimetableCell(
            trainID: trainID,
            stationID: stations[expectedStationIndex].id,
            kind: expectedKind
        )
        #expect(cell == expected)
    }

    @Test("右下から左上へ選んだ矩形の場合、セルが左上から行ごとに並ぶ")
    func cellsInRange() {
        let range = TimetableCellRange(
            anchorCell: Self.cell(trainIndex: 2, rowIndex: 2),
            focusedCell: Self.cell(trainIndex: 1, rowIndex: 1)
        )

        let cells = Self.order.cells(in: range)

        let expected = [
            [Self.cell(trainIndex: 1, rowIndex: 1), Self.cell(trainIndex: 2, rowIndex: 1)],
            [Self.cell(trainIndex: 1, rowIndex: 2), Self.cell(trainIndex: 2, rowIndex: 2)],
        ]
        #expect(cells == expected)
    }

    @Test("着と発の両方が矩形に入る駅の場合、駅が 1 つにまとまる")
    func stationIDsInRange() {
        let range = TimetableCellRange(
            anchorCell: Self.cell(trainIndex: 0, rowIndex: 0),
            focusedCell: Self.cell(trainIndex: 0, rowIndex: 2)
        )

        let stationIDs = Self.order.stationIDs(in: range)

        let expected = [Self.stations[0].id, Self.stations[1].id]
        #expect(stationIDs == expected)
    }

    struct PastePlacementsTests {
        @Test("選んだ矩形が貼る値の整数倍の場合、貼る位置が矩形全体になり、値が繰り返して並ぶ")
        func repeatToFill() {
            let range = TimetableCellRange(
                anchorCell: TimetableCellOrderTests.cell(trainIndex: 0, rowIndex: 0),
                focusedCell: TimetableCellOrderTests.cell(trainIndex: 1, rowIndex: 1)
            )

            let placements = TimetableCellOrderTests.order.pastePlacements(
                of: [["x"]],
                into: range
            )

            let expected = [
                TimetableCellOrderTests.cell(trainIndex: 0, rowIndex: 0): "x",
                TimetableCellOrderTests.cell(trainIndex: 1, rowIndex: 0): "x",
                TimetableCellOrderTests.cell(trainIndex: 0, rowIndex: 1): "x",
                TimetableCellOrderTests.cell(trainIndex: 1, rowIndex: 1): "x",
            ]
            #expect(placements == expected)
        }

        struct Case: Sendable {
            var range: TimetableCellRange
            var values: [[String]]
            var expected: [TimetableCell: String]
        }

        @Test(
            "選んだ矩形が貼る値の整数倍でない場合、貼る位置が矩形の左上から値 1 回分になり、表の外にはみ出した値は含まれない",
            arguments: [
                Case(
                    range: .init(
                        anchorCell: TimetableCellOrderTests.cell(trainIndex: 3, rowIndex: 3),
                        focusedCell: TimetableCellOrderTests.cell(trainIndex: 3, rowIndex: 3)
                    ),
                    values: [["a", "b"], ["c", "d"]],
                    expected: [TimetableCellOrderTests.cell(trainIndex: 3, rowIndex: 3): "a"]
                ),
                Case(
                    range: .init(
                        anchorCell: TimetableCellOrderTests.cell(trainIndex: 0, rowIndex: 1),
                        focusedCell: TimetableCellOrderTests.cell(trainIndex: 0, rowIndex: 1)
                    ),
                    values: [["a"], ["b"]],
                    expected: [
                        TimetableCellOrderTests.cell(trainIndex: 0, rowIndex: 1): "a",
                        TimetableCellOrderTests.cell(trainIndex: 0, rowIndex: 2): "b",
                    ]
                ),
            ]
        )
        func pasteOnce(testCase: Case) {
            let placements = TimetableCellOrderTests.order.pastePlacements(
                of: testCase.values,
                into: testCase.range
            )

            #expect(placements == testCase.expected)
        }
    }
}
