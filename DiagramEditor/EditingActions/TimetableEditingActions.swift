import DiagramCore
import SwiftUI

@MainActor
struct TimetableEditingActions {
    let document: DiagramDocument
    let undoManager: UndoManager?
    let timetableID: Timetable.ID
    let direction: TrainDirection
    let selection: EditorSelection
    let clipboard: TimetableClipboard
    let pasteShiftMinutes: Int
    var onRequestStationTimeCopy: (() -> Void)?
    let onEditingFailure: (any Error) -> Void

    var hasFocusedCell: Bool { selection.focusedCell != nil }

    var hasSelectedTrains: Bool { !selection.trainIDs.isEmpty }

    var canPaste: Bool {
        switch clipboard.content {
        case .trains: canPasteTrains
        case .stationTimeEntries: selection.cellRange != nil
        case nil: false
        }
    }

    var canPasteTrains: Bool {
        guard case let .trains(trainCopy) = clipboard.content else { return false }

        return !trainCopy.trains.isEmpty
    }

    private var focusedStationID: Station.ID? { selection.focusedCell?.stationID }

    func enterTime(
        _ text: String,
        at cell: TimetableCell
    ) throws {
        do {
            try document.editRoute(
                actionName: "EnterTime",
                undoManager: undoManager
            ) { route in
                try route.enterTime(
                    text,
                    ofTrain: cell.trainID,
                    in: timetableID,
                    at: cell.stationID,
                    kind: cell.kind
                )
            }
        } catch {
            onEditingFailure(error)
            throw error
        }
    }

    func shiftTimes(
        by minutes: Int,
        scope: FocusedTimeShiftScope
    ) {
        guard let focusedCell = selection.focusedCell else { return }

        let reference = focusedCell.stationTimeReference
        let timeShiftScope: TimeShiftScope =
            switch scope {
            case .focusedTimeAndLaterInStation: .timeAndLaterInStation(reference)
            case .focusedTimeAndLater: .timeAndLater(reference)
            }
        let timeShift = TrainTimeShift(
            trainIDs: selection.trainIDs,
            scope: timeShiftScope,
            minutes: minutes
        )
        editRoute(
            applying: timeShift,
            actionName: "ShiftTimes"
        )
    }

    /// ダイヤグラムは、表示していない向きの列車を動かさず、ドラッグで掴んだ時刻を基準にする。このため、選択とフォーカスからではなく引数で対象を受け取る。
    func shiftTimes(_ timeShift: TrainTimeShift) {
        editRoute(
            applying: timeShift,
            actionName: "MoveTrain"
        )
    }

    func setHandling(_ handling: StationHandling) {
        let target = makeEditTarget().handlingTarget
        guard let target else { return }

        editRoute(actionName: "ChangeStationHandling") { route in
            for stationID in target.stationIDs {
                try route.setHandling(
                    handling,
                    ofTrains: target.trainIDs,
                    in: timetableID,
                    at: stationID
                )
            }
        }
    }

    func togglePassAndStop() {
        let target = makeEditTarget().handlingTarget
        guard let target else { return }

        editRoute(actionName: "ChangeStationHandling") { route in
            for stationID in target.stationIDs {
                try route.togglePassAndStop(
                    ofTrains: target.trainIDs,
                    in: timetableID,
                    at: stationID
                )
            }
        }
    }

    func keepsSelection(onSecondaryClickAt cell: TimetableCell) -> Bool {
        makeEditTarget().keepsSelection(onSecondaryClickAt: cell)
    }

    func clearSelectedTimes() {
        let cells = makeEditTarget().selectedCells()
        editRoute(actionName: "ClearTime") { route in
            try clearTimes(
                of: cells,
                in: &route
            )
        }
    }

    func setOriginAtFocusedStation() {
        guard let focusedStationID else { return }

        editRoute(actionName: "StartAtThisStation") { route in
            try route.setOrigin(
                ofTrains: selection.trainIDs,
                in: timetableID,
                at: focusedStationID
            )
        }
    }

    func setTerminalAtFocusedStation() {
        guard let focusedStationID else { return }

        editRoute(actionName: "TerminateAtThisStation") { route in
            try route.setTerminal(
                ofTrains: selection.trainIDs,
                in: timetableID,
                at: focusedStationID
            )
        }
    }

    func insertStationTime() {
        guard let cell = selection.focusedCell else { return }

        editRoute(actionName: "InsertStationTime") { route in
            try route.insertStationTime(
                ofTrain: cell.trainID,
                in: timetableID,
                at: cell.stationID
            )
        }
    }

    func removeStationTime() {
        guard let cell = selection.focusedCell else { return }

        editRoute(actionName: "DeleteStationTime") { route in
            try route.removeStationTime(
                ofTrain: cell.trainID,
                in: timetableID,
                at: cell.stationID
            )
        }
    }

    /// 足した列車の先頭のセルにフォーカスする。
    func insertNewTrain(_ position: TrainInsertionPosition = .afterSelection) {
        let index = makeEditTarget().insertionIndex(of: position)

        var newTrainID: Train.ID?
        editRoute(actionName: "InsertTrain") { route in
            newTrainID = try route.insertNewTrain(
                direction: direction,
                at: index,
                in: timetableID
            )
        }
        guard let newTrainID else { return }

        let firstCell = makeEditTarget().cellOrder.firstCell(of: newTrainID)
        if let firstCell {
            selection.focus(firstCell)
        } else {
            selection.selectTrain(newTrainID)
        }
    }

    func removeSelectedTrains() {
        editRoute(actionName: "DeleteTrains") { route in
            try route.removeTrains(
                selection.trainIDs,
                in: timetableID
            )
        }
    }

    func duplicateSelectedTrains() {
        var duplicateIDs: Set<Train.ID> = []
        editRoute(actionName: "DuplicateTrains") { route in
            duplicateIDs = try route.duplicateTrains(
                selection.trainIDs,
                in: timetableID
            )
        }
        selection.selectTrains(duplicateIDs)
    }

    func moveSelectedTrains(toOffset destination: Int) {
        editRoute(actionName: "ReorderTrains") { route in
            try route.moveTrains(
                selection.trainIDs,
                direction: direction,
                toOffset: destination,
                in: timetableID
            )
        }
    }

    func editTrains(
        _ trainIDs: Set<Train.ID>,
        actionName: LocalizedStringResource,
        _ body: @escaping (inout Train) -> Void
    ) {
        editRoute(actionName: actionName) { route in
            for trainID in trainIDs {
                try route.updateTrain(trainID, in: timetableID, body)
            }
        }
    }

    func copy() {
        let target = makeEditTarget()
        guard selection.cellRange != nil else {
            clipboard.copyTrains(
                target.selectedTrains(),
                stations: document.route.stations
            )
            return
        }

        let entries = target.stationTimeEntriesInRange()
        guard let entries else { return }

        clipboard.copyStationTimeEntries(entries)
    }

    func cut() {
        copy()

        let target = makeEditTarget()
        guard selection.cellRange != nil else {
            let cutTrainIDs = Set(target.selectedTrains().map(\.id))
            editRoute(actionName: "CutTrains") { route in
                try route.removeTrains(
                    cutTrainIDs,
                    in: timetableID
                )
            }
            return
        }

        let cells = target.cellsInRange()
        guard let cells else { return }

        editRoute(actionName: "CutTimes") { route in
            try clearTimes(
                of: cells.flatMap { $0 },
                in: &route
            )
        }
    }

    func paste() {
        switch clipboard.content {
        case .trains:
            pasteTrains()

        case let .stationTimeEntries(entries):
            let entriesByTrainID = makeEditTarget().entriesByTrainID(placing: entries)
            guard let entriesByTrainID else { return }

            editRoute(actionName: "PasteTimes") { route in
                try route.pasteStationTimeEntries(
                    entriesByTrainID,
                    in: timetableID
                )
            }

        case nil:
            break
        }
    }

    /// 点にフォーカスしていても時刻ではなく列車をコピーする。
    func copyTrainsInBothDirections() {
        clipboard.copyTrains(
            makeEditTarget().selectedTrainsInBothDirections(),
            stations: document.route.stations
        )
    }

    func cutTrainsInBothDirections() {
        let cutTrains = makeEditTarget().selectedTrainsInBothDirections()
        clipboard.copyTrains(
            cutTrains,
            stations: document.route.stations
        )
        editRoute(actionName: "CutTrains") { route in
            try route.removeTrains(
                Set(cutTrains.map(\.id)),
                in: timetableID
            )
        }
    }

    func pasteTrains() {
        guard case let .trains(trainCopy) = clipboard.content else { return }

        let target = makeEditTarget()
        let shiftMinutes = trainCopy.shiftMinutesForNextPaste(step: pasteShiftMinutes)
        var pastedIDs: [Train.ID]?
        editRoute(actionName: "PasteTrains") { route in
            var ids: [Train.ID] = []
            for trainDirection in TrainDirection.allCases {
                let trains = trainCopy.trains.filter { $0.direction == trainDirection }
                guard !trains.isEmpty else { continue }

                ids += try route.pasteTrains(
                    trains,
                    copiedFrom: trainCopy.sourceStations,
                    direction: trainDirection,
                    at: target.indexAfterSelection(in: trainDirection),
                    in: timetableID,
                    shiftMinutes: shiftMinutes
                )
            }
            pastedIDs = ids
        }
        if let pastedIDs {
            clipboard.recordTrainPaste()
            selection.selectTrains(Set(pastedIDs))
        }
    }

    private func clearTimes(
        of cells: [TimetableCell],
        in route: inout Route
    ) throws {
        for cell in cells {
            try route.clearTime(
                ofTrain: cell.trainID,
                in: timetableID,
                at: cell.stationID,
                kind: cell.kind
            )
        }
    }

    func joinFocusedTrain() {
        guard let cell = selection.focusedCell else { return }

        editRoute(actionName: "JoinTrains") { route in
            try route.joinTrain(
                cell.trainID,
                in: timetableID,
                at: cell.stationID
            )
        }
    }

    func splitFocusedTrain() {
        guard let cell = selection.focusedCell else { return }

        editRoute(actionName: "SplitTrain") { route in
            try route.splitTrain(
                cell.trainID,
                in: timetableID,
                at: cell.stationID
            )
        }
    }

    /// 選んだ列車が複数なら、その列車だけを並べ替える。
    func sortTrainsByHandling() {
        guard let focusedStationID else { return }

        let target: TrainSortTarget =
            selection.trainIDs.count > 1 ? .trains(selection.trainIDs) : .all
        editRoute(actionName: "SortTrains") { route in
            try route.sortTrainsByHandling(
                at: focusedStationID,
                direction: direction,
                in: timetableID,
                target: target
            )
        }
    }

    func sortTrainsByTrainType() {
        let target: TrainSortTarget =
            selection.trainIDs.count > 1 ? .trains(selection.trainIDs) : .all
        editRoute(actionName: "SortTrains") { route in
            try route.sortTrainsByTrainType(
                direction: direction,
                in: timetableID,
                target: target
            )
        }
    }

    func copyTimes(
        from source: StationTimeReference,
        addingMinutes minutes: Int
    ) {
        guard let cell = selection.focusedCell else { return }

        editRoute(actionName: "CopyTimeFromStation") { route in
            try route.copyTimes(
                ofTrains: selection.trainIDs,
                in: timetableID,
                from: source,
                to: .init(stationID: cell.stationID, kind: cell.kind),
                addingMinutes: minutes
            )
        }
    }

    private func makeEditTarget() -> TimetableEditTarget {
        .init(
            route: document.route,
            timetableID: timetableID,
            direction: direction,
            selection: selection
        )
    }

    private func editRoute(
        applying timeShift: TrainTimeShift,
        actionName: LocalizedStringResource
    ) {
        editRoute(actionName: actionName) { route in
            route = try timeShift.applied(
                to: route,
                in: timetableID
            )
        }
    }

    private func editRoute(
        actionName: LocalizedStringResource,
        _ body: (inout Route) throws -> Void
    ) {
        do {
            try document.editRoute(
                actionName: actionName,
                undoManager: undoManager,
                body
            )
        } catch {
            onEditingFailure(error)
        }
    }
}

extension FocusedValues {
    @Entry var timetableEditingActions: TimetableEditingActions?
}

enum TrainInsertionPosition {
    case afterSelection
    case before(Train.ID)
    case after(Train.ID)
    case end
}

enum FocusedTimeShiftScope {
    case focusedTimeAndLaterInStation
    case focusedTimeAndLater
}
