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

        selection.extendTrainSelection(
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

        selection.extendTrainSelection(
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

        selection.extendTrainSelection(
            to: Self.trainIDs[4],
            in: Self.trainIDs
        )
        selection.extendTrainSelection(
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

        selection.extendTrainSelection(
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

        selection.extendTrainSelection(
            to: Self.trainIDs[2],
            in: Self.trainIDs
        )
        selection.extendTrainSelection(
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

        selection.extendTrainSelection(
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

        selection.extendTrainSelection(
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

    @MainActor
    struct CellRangeTests {
        private static let stations: [Station] = (0..<3).map { index in
            Station(
                name: "駅\(index)",
                timeFormat: .departure
            )
        }
        private static let order = TimetableCellOrder(
            stations: stations,
            trainIDs: EditorSelectionTests.trainIDs,
            direction: .down
        )

        private static func cell(
            trainIndex: Int,
            stationIndex: Int
        ) -> TimetableCell {
            .init(
                trainID: EditorSelectionTests.trainIDs[trainIndex],
                stationID: stations[stationIndex].id,
                kind: .departure
            )
        }

        @Test("セルから範囲選択した場合、選択した列車が矩形に入る列車になり、矩形が起点のセルから範囲選択したセルまでになる")
        func extendCellRange() {
            let selection = EditorSelection()
            let anchorCell = Self.cell(trainIndex: 3, stationIndex: 0)
            let targetCell = Self.cell(trainIndex: 1, stationIndex: 2)
            selection.focus(anchorCell)

            selection.extendCellRange(
                to: targetCell,
                in: Self.order
            )

            let expectedTrainIDs = Set(EditorSelectionTests.trainIDs[1...3])
            let expectedRange = TimetableCellRange(
                anchorCell: anchorCell,
                focusedCell: targetCell
            )
            #expect(selection.trainIDs == expectedTrainIDs)
            #expect(selection.cellRange == expectedRange)
        }

        @Test("列ヘッダから選んだ場合、セルの矩形が無くなる")
        func extendTrainSelectionClearsCellRange() {
            let selection = EditorSelection()
            selection.focus(Self.cell(trainIndex: 0, stationIndex: 0))

            selection.extendTrainSelection(
                to: EditorSelectionTests.trainIDs[2],
                in: EditorSelectionTests.trainIDs
            )

            #expect(selection.cellRange == nil)
        }

        @Test("起点のセルの列車が消えた場合、セルの矩形が無くなる")
        func removeAnchorTrain() {
            let selection = EditorSelection()
            selection.focus(Self.cell(trainIndex: 0, stationIndex: 0))
            selection.extendCellRange(
                to: Self.cell(trainIndex: 2, stationIndex: 1),
                in: Self.order
            )

            selection.removeMissingTrains(keeping: Set(EditorSelectionTests.trainIDs.dropFirst()))

            #expect(selection.cellRange == nil)
        }
    }
}
