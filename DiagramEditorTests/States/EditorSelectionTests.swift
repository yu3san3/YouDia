import DiagramCore
import Testing

@testable import DiagramEditor

@MainActor
struct EditorSelectionTests {
    private static let trainIDs: [Train.ID] = (0..<5).map { _ in .init() }

    @Test(
        "起点の列車から範囲選択した場合、選択が間の列車すべてになる",
        arguments: [
            (1, 3),
            (3, 1),
        ]
    )
    func extendFromAnchor(
        anchorIndex: Int,
        targetIndex: Int
    ) {
        let selection = EditorSelection()
        selection.selectTrain(Self.trainIDs[anchorIndex])

        selection.extendSelection(
            to: Self.trainIDs[targetIndex],
            in: Self.trainIDs
        )

        let expected = Set(Self.trainIDs[1...3])
        #expect(selection.trainIDs == expected)
    }

    @Test("Command で選んだ列車から範囲選択した場合、選択がそれまでの選択と範囲を合わせたものになる")
    func extendFromToggledTrain() {
        let selection = EditorSelection()
        selection.selectTrain(Self.trainIDs[0])
        selection.toggleTrain(Self.trainIDs[2])

        selection.extendSelection(
            to: Self.trainIDs[4],
            in: Self.trainIDs
        )

        let expected = Set([Self.trainIDs[0]] + Self.trainIDs[2...4])
        #expect(selection.trainIDs == expected)
    }

    @Test("続けて範囲選択した場合、選択が起点から最後に範囲選択した列車までに置き換わる")
    func extendTwice() {
        let selection = EditorSelection()
        selection.selectTrain(Self.trainIDs[0])

        selection.extendSelection(
            to: Self.trainIDs[4],
            in: Self.trainIDs
        )
        selection.extendSelection(
            to: Self.trainIDs[2],
            in: Self.trainIDs
        )

        let expected = Set(Self.trainIDs[0...2])
        #expect(selection.trainIDs == expected)
    }

    @Test("起点の列車が無い場合、選択がそれまでの選択に範囲選択した列車を足したものになる")
    func extendWithoutAnchor() {
        let selection = EditorSelection()
        selection.selectTrains([Self.trainIDs[0]])

        selection.extendSelection(
            to: Self.trainIDs[2],
            in: Self.trainIDs
        )

        let expected: Set = [Self.trainIDs[0], Self.trainIDs[2]]
        #expect(selection.trainIDs == expected)
    }

    @Test("起点の列車が無い状態から続けて範囲選択した場合、選択が最初に範囲選択した列車を起点にした範囲とそれまでの選択を合わせたものになる")
    func extendTwiceWithoutAnchor() {
        let selection = EditorSelection()
        selection.selectTrains([Self.trainIDs[0]])

        selection.extendSelection(
            to: Self.trainIDs[2],
            in: Self.trainIDs
        )
        selection.extendSelection(
            to: Self.trainIDs[4],
            in: Self.trainIDs
        )

        let expected = Set([Self.trainIDs[0]] + Self.trainIDs[2...4])
        #expect(selection.trainIDs == expected)
    }

    @Test("範囲選択の前の選択から列車が消えた場合、範囲選択した選択に消えた列車が戻らない")
    func extendAfterBaseTrainRemoved() {
        let selection = EditorSelection()
        selection.selectTrain(Self.trainIDs[0])
        selection.toggleTrain(Self.trainIDs[2])
        selection.removeMissingTrains(keeping: Set(Self.trainIDs.dropFirst()))

        selection.extendSelection(
            to: Self.trainIDs[4],
            in: Array(Self.trainIDs.dropFirst())
        )

        let expected = Set(Self.trainIDs[2...4])
        #expect(selection.trainIDs == expected)
    }

    @Test("セルにフォーカスがある場合、フォーカスが同じ行のまま範囲選択した列車へ移る")
    func extendMovesFocus() {
        let stationID = Station.ID()
        let selection = EditorSelection()
        selection.focus(
            .init(
                trainID: Self.trainIDs[0],
                stationID: stationID,
                kind: .departure
            )
        )

        selection.extendSelection(
            to: Self.trainIDs[3],
            in: Self.trainIDs
        )

        let expected = TimetableCell(
            trainID: Self.trainIDs[3],
            stationID: stationID,
            kind: .departure
        )
        #expect(selection.focusedCell == expected)
    }

    @Test("フォーカスのある列車を選び直した場合、フォーカスが残る")
    func reselectFocusedTrainKeepsFocus() {
        let cell = TimetableCell(
            trainID: Self.trainIDs[0],
            stationID: Station.ID(),
            kind: .departure
        )
        let selection = EditorSelection()
        selection.focus(cell)

        selection.selectTrain(Self.trainIDs[0])

        #expect(selection.focusedCell == cell)
    }

    struct TimetableCellTests {
        @Test(
            "先頭のセルを求めた場合、列車の向きで最初に通る駅の、最初に並ぶ時刻の種類のセルになる",
            arguments: [
                (TrainDirection.down, 0, StationTime.TimeKind.arrival),
                (TrainDirection.up, 1, StationTime.TimeKind.departure),
            ]
        )
        func first(
            direction: TrainDirection,
            expectedStationIndex: Int,
            expectedKind: StationTime.TimeKind
        ) {
            let stations: [Station] = [
                .init(name: "A", timeFormat: .arrivalAndDeparture),
                .init(name: "B", timeFormat: .departure),
            ]
            let trainID = Train.ID()

            let cell = TimetableCell.first(
                of: trainID,
                stations: stations,
                direction: direction
            )

            let expected = TimetableCell(
                trainID: trainID,
                stationID: stations[expectedStationIndex].id,
                kind: expectedKind
            )
            #expect(cell == expected)
        }
    }
}
