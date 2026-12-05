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
            try document.edit("EnterTime", undoManager: undoManager) { route in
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
        edit("ShiftTimes") { route in
            for trainID in selection.trainIDs {
                try route.shiftTimes(
                    ofTrain: trainID,
                    in: timetableID,
                    by: minutes,
                    scope: timeShiftScope
                )
            }
        }
    }

    /// ダイヤグラムでドラッグした列車と駅は選択と一致しないことがあるため、選択ではなく引数で対象を受け取る。
    func shiftTimes(_ timeShift: TrainTimeShift) {
        edit("MoveTrain") { route in
            route = try timeShift.applied(
                to: route,
                in: timetableID
            )
        }
    }

    func shiftWholeTrainTimes(by minutes: Int) {
        edit("ShiftTimes") { route in
            for trainID in selection.trainIDs {
                try route.shiftTimes(
                    ofTrain: trainID,
                    in: timetableID,
                    by: minutes,
                    scope: .wholeTrain
                )
            }
        }
    }

    func setHandling(_ handling: StationHandling) {
        let target = makeEditTarget().handlingTarget
        guard let target else { return }

        edit("ChangeStationHandling") { route in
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

        edit("ChangeStationHandling") { route in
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
        edit("ClearTime") { route in
            try clearTimes(
                of: cells,
                in: &route
            )
        }
    }

    func setOriginAtFocusedStation() {
        guard let focusedStationID else { return }

        edit("StartAtThisStation") { route in
            try route.setOrigin(
                ofTrains: selection.trainIDs,
                in: timetableID,
                at: focusedStationID
            )
        }
    }

    func setTerminalAtFocusedStation() {
        guard let focusedStationID else { return }

        edit("TerminateAtThisStation") { route in
            try route.setTerminal(
                ofTrains: selection.trainIDs,
                in: timetableID,
                at: focusedStationID
            )
        }
    }

    func insertStationTime() {
        guard let cell = selection.focusedCell else { return }

        edit("InsertStationTime") { route in
            try route.insertStationTime(
                ofTrain: cell.trainID,
                in: timetableID,
                at: cell.stationID
            )
        }
    }

    func deleteStationTime() {
        guard let cell = selection.focusedCell else { return }

        edit("DeleteStationTime") { route in
            try route.deleteStationTime(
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
        edit("InsertTrain") { route in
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
        edit("DeleteTrains") { route in
            try route.removeTrains(
                selection.trainIDs,
                in: timetableID
            )
        }
    }

    func duplicateSelectedTrains() {
        var duplicateIDs: Set<Train.ID> = []
        edit("DuplicateTrains") { route in
            duplicateIDs = try route.duplicateTrains(
                selection.trainIDs,
                in: timetableID
            )
        }
        selection.selectTrains(duplicateIDs)
    }

    func moveSelectedTrains(toOffset destination: Int) {
        edit("ReorderTrains") { route in
            try route.moveTrains(
                selection.trainIDs,
                direction: direction,
                toOffset: destination,
                in: timetableID
            )
        }
    }

    func updateTrains(
        _ trainIDs: Set<Train.ID>,
        _ actionName: LocalizedStringResource,
        _ body: @escaping (inout Train) -> Void
    ) {
        edit(actionName) { route in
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
            edit("CutTrains") { route in
                try route.removeTrains(
                    cutTrainIDs,
                    in: timetableID
                )
            }
            return
        }

        let cells = target.cellsInRange()
        guard let cells else { return }

        edit("CutTimes") { route in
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

            edit("PasteTimes") { route in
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
        edit("CutTrains") { route in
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
        edit("PasteTrains") { route in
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

        edit("JoinTrains") { route in
            try route.joinTrain(
                cell.trainID,
                in: timetableID,
                at: cell.stationID
            )
        }
    }

    func splitFocusedTrain() {
        guard let cell = selection.focusedCell else { return }

        edit("SplitTrain") { route in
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
        edit("SortTrains") { route in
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
        edit("SortTrains") { route in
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

        edit("CopyTimeFromStation") { route in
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

    private func edit(
        _ actionName: LocalizedStringResource,
        _ body: (inout Route) throws -> Void
    ) {
        do {
            try document.edit(actionName, undoManager: undoManager, body)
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
