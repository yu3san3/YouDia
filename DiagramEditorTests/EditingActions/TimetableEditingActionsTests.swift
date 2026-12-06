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
        document.editRoute(
            actionName: "",
            undoManager: nil
        ) { $0 = .sample }
    }

    private var timetable: Timetable { document.route.timetables[0] }

    private var downTrains: [Train] { timetable.downTrains }

    private var upTrains: [Train] { timetable.upTrains }

    private var stations: [Station] { document.route.stations }

    @Test("セルを範囲で選んだ場合、駅扱いの変更の対象が範囲にある駅と列車になる")
    func handlingOfCellRange() {
        let actions = makeTimetableEditingActions()
        selection.focus(
            document.route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 1,
                kind: .arrival
            ))
        selection.extendCellRange(
            to: document.route.cellInFirstDownTimetable(
                trainIndex: 1,
                stationIndex: 1,
                kind: .departure
            ),
            in: document.route.firstDownTimetableCellOrder
        )

        actions.setHandling(.pass)

        let handlingsInRange = downTrains.map { $0.handling(at: stations[1].id) }
        let handlingsOutOfRange = downTrains.map { $0.handling(at: stations[0].id) }
        #expect(handlingsInRange == [.pass, .pass])
        #expect(handlingsOutOfRange == [.stop, .stop])
    }

    @Test("範囲を選んでいる場合、右クリックしたセルの駅と列車が範囲にあるときだけ選択が残る")
    func keepsSelectionInCellRange() {
        let actions = makeTimetableEditingActions()
        selection.focus(
            document.route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 0,
                kind: .departure
            ))
        selection.extendCellRange(
            to: document.route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 1,
                kind: .arrival
            ),
            in: document.route.firstDownTimetableCellOrder
        )

        let keepsOnCellInRange = actions.keepsSelection(
            onSecondaryClickAt: document.route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 1,
                kind: .departure
            )
        )
        let keepsOnCellOfOtherTrain = actions.keepsSelection(
            onSecondaryClickAt: document.route.cellInFirstDownTimetable(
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
            onSecondaryClickAt: document.route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 2,
                kind: .arrival
            )
        )
        let keepsOnOtherTrain = actions.keepsSelection(
            onSecondaryClickAt: document.route.cellInFirstDownTimetable(
                trainIndex: 1,
                stationIndex: 2,
                kind: .arrival
            )
        )

        #expect(keepsOnSelectedTrain)
        #expect(!keepsOnOtherTrain)
    }

    @Test("範囲を選んで時刻を消した場合、範囲の時刻だけが消える")
    func clearTimesInRange() {
        let departureOutOfRange = downTrains[1].stationTimes[stations[1].id]?.departure
        let actions = makeTimetableEditingActions()
        selection.focus(
            document.route.cellInFirstDownTimetable(
                trainIndex: 1,
                stationIndex: 0,
                kind: .departure
            ))
        selection.extendCellRange(
            to: document.route.cellInFirstDownTimetable(
                trainIndex: 1,
                stationIndex: 1,
                kind: .arrival
            ),
            in: document.route.firstDownTimetableCellOrder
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
            document.route.cellInFirstDownTimetable(
                trainIndex: 1,
                stationIndex: 0,
                kind: .departure
            ))

        actions.copy()
        selection.focus(
            document.route.cellInFirstDownTimetable(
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

    @Test("ダイヤグラムで点にフォーカスして列車をコピーし貼り付けた場合、時刻ではなく列車が選んだ列車の直後に入る")
    func copyAndPasteTrainsWhileCellFocused() {
        let actions = makeTimetableEditingActions()
        selection.focus(
            document.route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 0,
                kind: .departure
            ))

        actions.copyTrainsInBothDirections()
        actions.pasteTrains()

        let numbers = downTrains.map(\.number)
        #expect(numbers == ["307", "307", "1093"])
    }

    @Test("上りと下りの列車をコピーして貼り付けた場合、それぞれ元の向きで同じ向きの選んだ列車の直後に入り、貼り付けた列車が選ばれる")
    func copyAndPasteTrainsInBothDirections() {
        let actions = makeTimetableEditingActions()
        selection.selectTrains([downTrains[0].id, upTrains[0].id])

        actions.copyTrainsInBothDirections()
        actions.pasteTrains()

        let downNumbers = downTrains.map(\.number)
        let upNumbers = upTrains.map(\.number)
        let pastedTrainIDs: Set<Train.ID> = [downTrains[1].id, upTrains[1].id]
        #expect(downNumbers == ["307", "307", "1093"])
        #expect(upNumbers == ["100", "100"])
        #expect(selection.trainIDs == pastedTrainIDs)
    }

    @Test("時刻をコピーした場合、ダイヤグラムで列車を貼り付けられない")
    func cannotPasteTrainsAfterCopyingTimes() {
        let actions = makeTimetableEditingActions()
        selection.focus(
            document.route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 0,
                kind: .departure
            ))

        actions.copy()

        #expect(!actions.canPasteTrains)
    }

    @Test("上りと下りの列車を切り取った場合、両方の向きから列車が消える")
    func cutTrainsInBothDirections() {
        let actions = makeTimetableEditingActions()
        selection.selectTrains([downTrains[0].id, upTrains[0].id])

        actions.cutTrainsInBothDirections()

        let downNumbers = downTrains.map(\.number)
        #expect(downNumbers == ["1093"])
        #expect(upTrains.isEmpty)
    }

    @Test("列車を挿入した場合、フォーカスが足した列車の先頭のセルに移る")
    func insertNewTrainFocusesFirstCell() {
        let actions = makeTimetableEditingActions()
        selection.selectTrain(downTrains[0].id)

        actions.insertNewTrain(.before(downTrains[1].id))

        let firstCellOfInsertedTrain = document.route.cellInFirstDownTimetable(
            trainIndex: 1,
            stationIndex: 0,
            kind: .departure
        )
        #expect(downTrains.count == 3)
        #expect(selection.focusedCell == firstCellOfInsertedTrain)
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
