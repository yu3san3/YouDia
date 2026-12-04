import DiagramCore
import Testing

@testable import DiagramEditor

struct TimetableKeyResponseTests {
    private static let station = Station(
        name: "駅",
        timeFormat: .arrivalAndDeparture
    )
    private static let trainIDs: [Train.ID] = (0..<2).map { _ in .init() }
    private static let cellOrder = TimetableCellOrder(
        stations: [station],
        trainIDs: trainIDs,
        direction: .down
    )

    @Test(
        "フォーカスがない場合、右か下の矢印は先頭のセルにフォーカスし、ほかのキーはほかの受け手に渡る",
        arguments: [
            (CanvasKeyPress.Key.rightArrow, true),
            (.downArrow, true),
            (.leftArrow, false),
            (.upArrow, false),
        ]
    )
    func keyWithoutFocus(
        key: CanvasKeyPress.Key,
        focusesFirstCell: Bool
    ) {
        let firstCell = Self.cell(
            trainIndex: 0,
            kind: .arrival
        )

        let response = makeTimetableKeyResponse(
            key,
            focusedCell: nil
        )

        let expected: TimetableKeyResponse = focusesFirstCell ? .focus(firstCell) : .passThrough
        #expect(response == expected)
    }

    @Test("端のセルから外へ動かす場合、キーは受け取られ、選択が変わらない")
    func moveOutOfEdge() {
        let response = makeTimetableKeyResponse(
            .upArrow,
            focusedCell: Self.cell(
                trainIndex: 0,
                kind: .arrival
            )
        )

        #expect(response == .consumeWithoutChange)
    }

    @Test(
        "Shift を押して動かす場合、矢印は範囲を広げ、Tab は範囲を広げずに左へ動く",
        arguments: [
            (
                CanvasKeyPress.Key.downArrow,
                TimetableKeyResponse.extendCellRange(
                    to: cell(
                        trainIndex: 1,
                        kind: .departure
                    )
                )
            ),
            (
                .tab,
                .focus(
                    cell(
                        trainIndex: 0,
                        kind: .arrival
                    )
                )
            ),
        ]
    )
    func moveWithShift(
        key: CanvasKeyPress.Key,
        expected: TimetableKeyResponse
    ) {
        let response = makeTimetableKeyResponse(
            key,
            modifiers: .shift,
            focusedCell: Self.cell(
                trainIndex: 1,
                kind: .arrival
            )
        )

        #expect(response == expected)
    }

    @Test(
        "文字を押した場合、修飾キーのない時刻の文字だけが入力を始める",
        arguments: [
            (Character("5"), CanvasModifiers(), true),
            (":", CanvasModifiers(), true),
            ("5", .shift, true),
            ("5", .command, false),
            ("a", CanvasModifiers(), false),
        ]
    )
    func character(
        character: Character,
        modifiers: CanvasModifiers,
        beginsEditing: Bool
    ) {
        let focusedCell = Self.cell(
            trainIndex: 0,
            kind: .arrival
        )

        let response = makeTimetableKeyResponse(
            .character(character),
            modifiers: modifiers,
            focusedCell: focusedCell
        )

        let expected: TimetableKeyResponse =
            beginsEditing
            ? .beginEditing(
                focusedCell,
                initialText: String(character)
            )
            : .passThrough
        #expect(response == expected)
    }

    private static func cell(
        trainIndex: Int,
        kind: StationTime.TimeKind
    ) -> TimetableCell {
        .init(
            trainID: trainIDs[trainIndex],
            stationID: station.id,
            kind: kind
        )
    }

    private func makeTimetableKeyResponse(
        _ key: CanvasKeyPress.Key,
        modifiers: CanvasModifiers = [],
        focusedCell: TimetableCell?
    ) -> TimetableKeyResponse {
        .init(
            .init(
                key: key,
                modifiers: modifiers
            ),
            focusedCell: focusedCell,
            cellOrder: Self.cellOrder
        )
    }
}
