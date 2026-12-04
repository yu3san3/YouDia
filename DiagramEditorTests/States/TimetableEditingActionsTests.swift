import DiagramCore
import Testing

@testable import DiagramEditor

/// 下りの時刻表の行は、金山の発・山王の着・山王の発・名鉄名古屋の着の順に並ぶ。
@MainActor
struct TimetableEditingActionsTests {
    private let document = DiagramDocument()
    private let selection = EditorSelection()
    private let clipboard = TimetableClipboard()

    init() {
        document.edit(
            "",
            undoManager: nil
        ) { $0 = .sample }
    }

    private var timetable: Timetable { document.route.timetables[0] }

    private var downTrains: [Train] { timetable.downTrains }

    private var stations: [Station] { document.route.stations }

    @Test("セルを範囲で選んだ場合、集計と変更の対象が範囲にある駅と列車になる")
    func handlingOfCellRange() throws {
        let actions = makeTimetableEditingActions()
        selection.focus(
            cell(
                trainIndex: 0,
                stationIndex: 1,
                kind: .arrival
            ))
        selection.extendCellRange(
            to: cell(
                trainIndex: 1,
                stationIndex: 1,
                kind: .departure
            ),
            in: cellOrder
        )

        let summary = try #require(actions.handlingSummary)
        actions.setHandling(.pass)

        #expect(summary.stationNames == ["山王"])
        #expect(summary.coverage(of: .pass) == .someTargets)
        #expect(summary.coverage(of: .stop) == .someTargets)
        let handlingsInRange = downTrains.map { $0.handling(at: stations[1].id) }
        let handlingsOutOfRange = downTrains.map { $0.handling(at: stations[0].id) }
        #expect(handlingsInRange == [.pass, .pass])
        #expect(handlingsOutOfRange == [.stop, .stop])
    }

    @Test("範囲を選んでいる場合、右クリックしたセルの駅と列車が範囲にあるときだけ選択が残る")
    func keepsSelectionInCellRange() {
        let actions = makeTimetableEditingActions()
        selection.focus(
            cell(
                trainIndex: 0,
                stationIndex: 0,
                kind: .departure
            ))
        selection.extendCellRange(
            to: cell(
                trainIndex: 0,
                stationIndex: 1,
                kind: .arrival
            ),
            in: cellOrder
        )

        let keepsOnCellInRange = actions.keepsSelection(
            onSecondaryClickAt: cell(
                trainIndex: 0,
                stationIndex: 1,
                kind: .departure
            )
        )
        let keepsOnCellOfOtherTrain = actions.keepsSelection(
            onSecondaryClickAt: cell(
                trainIndex: 1,
                stationIndex: 0,
                kind: .departure
            )
        )

        #expect(keepsOnCellInRange)
        #expect(!keepsOnCellOfOtherTrain)
    }

    @Test("列車だけを選んでいる場合、右クリックしたセルがその列車にあれば選択が残る")
    func keepsSelectionOfTrainWithoutFocus() {
        let actions = makeTimetableEditingActions()
        selection.selectTrains([downTrains[0].id])

        let keepsOnSelectedTrain = actions.keepsSelection(
            onSecondaryClickAt: cell(
                trainIndex: 0,
                stationIndex: 2,
                kind: .arrival
            )
        )
        let keepsOnOtherTrain = actions.keepsSelection(
            onSecondaryClickAt: cell(
                trainIndex: 1,
                stationIndex: 2,
                kind: .arrival
            )
        )

        #expect(keepsOnSelectedTrain)
        #expect(!keepsOnOtherTrain)
    }

    @Test("1 駅 × 1 列車を選んだ場合だけ、その駅の時刻の欄ができる")
    func stationTimeFieldGroup() throws {
        let actions = makeTimetableEditingActions()
        selection.focus(
            cell(
                trainIndex: 1,
                stationIndex: 1,
                kind: .arrival
            ))

        let fieldGroup = try #require(actions.stationTimeFieldGroup)
        selection.extendCellRange(
            to: cell(
                trainIndex: 0,
                stationIndex: 1,
                kind: .arrival
            ),
            in: cellOrder
        )

        #expect(fieldGroup.fields.map(\.text) == ["1013", "1013"])
        #expect(actions.stationTimeFieldGroup == nil)
    }

    @Test("範囲を選んで時刻を消した場合、範囲の時刻だけが消える")
    func clearTimesInRange() {
        let departureOutOfRange = downTrains[1].stationTimes[stations[1].id]?.departure
        let actions = makeTimetableEditingActions()
        selection.focus(
            cell(
                trainIndex: 1,
                stationIndex: 0,
                kind: .departure
            ))
        selection.extendCellRange(
            to: cell(
                trainIndex: 1,
                stationIndex: 1,
                kind: .arrival
            ),
            in: cellOrder
        )

        actions.clearSelectedTimes()

        let stationTimes = downTrains[1].stationTimes
        #expect(stationTimes[stations[0].id]?.departure == nil)
        #expect(stationTimes[stations[1].id]?.arrival == nil)
        #expect(stationTimes[stations[1].id]?.departure == departureOutOfRange)
    }

    @Test("時刻をコピーして別のセルに貼り付けた場合、貼り付けたセルにコピーした時刻が入る")
    func copyAndPasteTimes() {
        let actions = makeTimetableEditingActions()
        let sourceDeparture = downTrains[1].stationTimes[stations[0].id]?.departure
        selection.focus(
            cell(
                trainIndex: 1,
                stationIndex: 0,
                kind: .departure
            ))

        actions.copy()
        selection.focus(
            cell(
                trainIndex: 0,
                stationIndex: 0,
                kind: .departure
            ))
        actions.paste()

        let pastedDeparture = downTrains[0].stationTimes[stations[0].id]?.departure
        #expect(pastedDeparture == sourceDeparture)
    }

    @Test("列車を切り取って貼り付けた場合、末尾に同じ列車が入り、貼り付けた列車が選ばれる")
    func cutAndPasteTrains() {
        let actions = makeTimetableEditingActions()
        selection.selectTrain(downTrains[0].id)

        actions.cut()
        let numbersAfterCut = downTrains.map(\.number)
        actions.paste()

        let numbersAfterPaste = downTrains.map(\.number)
        #expect(numbersAfterCut == ["1093"])
        #expect(numbersAfterPaste == ["1093", "307"])
        #expect(selection.trainIDs == [downTrains[1].id])
    }

    @Test("列車を挿入した場合、フォーカスが足した列車の先頭のセルに移る")
    func insertNewTrainFocusesFirstCell() {
        let actions = makeTimetableEditingActions()
        selection.selectTrain(downTrains[0].id)

        actions.insertNewTrain(.before(downTrains[1].id))

        let firstCellOfInsertedTrain = cell(
            trainIndex: 1,
            stationIndex: 0,
            kind: .departure
        )
        #expect(downTrains.count == 3)
        #expect(selection.focusedCell == firstCellOfInsertedTrain)
    }

    private var cellOrder: TimetableCellOrder {
        .init(
            stations: stations,
            trainIDs: downTrains.map(\.id),
            direction: .down
        )
    }

    private func cell(
        trainIndex: Int,
        stationIndex: Int,
        kind: StationTime.TimeKind
    ) -> TimetableCell {
        .init(
            trainID: downTrains[trainIndex].id,
            stationID: stations[stationIndex].id,
            kind: kind
        )
    }

    private func makeTimetableEditingActions() -> TimetableEditingActions {
        .init(
            document: document,
            undoManager: nil,
            timetableID: timetable.id,
            direction: .down,
            selection: selection,
            clipboard: clipboard,
            pasteShiftMinutes: 0,
            onEditingFailure: { error in
                Issue.record(error)
            }
        )
    }
}
