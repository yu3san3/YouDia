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

    var handlingSummary: StationHandlingSummary? {
        guard let handlingTarget else { return nil }

        let stationsByID = Dictionary(
            uniqueKeysWithValues: document.route.stations.map { ($0.id, $0) }
        )
        let targetStations = handlingTarget.stationIDs.compactMap { stationsByID[$0] }
        let allTrains = document.route.timetable(with: timetableID)?.allTrains ?? []
        let targetTrains = allTrains.filter { handlingTarget.trainIDs.contains($0.id) }
        return .init(
            stations: targetStations,
            trains: targetTrains
        )
    }

    var stationTimeFieldGroup: StationTimeFieldGroup? {
        guard let handlingTarget else { return nil }

        let stationIDs = handlingTarget.stationIDs
        let trainIDs = handlingTarget.trainIDs
        let isSingleStationTime = stationIDs.count == 1 && trainIDs.count == 1
        guard
            isSingleStationTime,
            let stationID = stationIDs.first,
            let trainID = trainIDs.first
        else { return nil }

        let station = document.route.stations.first { $0.id == stationID }
        let train = document.route.timetable(with: timetableID)?.train(with: trainID)
        guard
            let station,
            let train
        else { return nil }

        return .init(
            station: station,
            train: train
        )
    }

    private var focusedStationID: Station.ID? { selection.focusedCell?.stationID }

    private var directionTrains: [Train] {
        document.route.timetable(with: timetableID)?.trains(for: direction) ?? []
    }

    private var cellOrder: TimetableCellOrder {
        .init(
            stations: document.route.stations,
            trainIDs: directionTrains.map(\.id),
            direction: direction
        )
    }

    private var indexAfterSelection: Int {
        let trains = directionTrains
        let lastSelectedIndex = trains.lastIndex { selection.trainIDs.contains($0.id) }
        return lastSelectedIndex.map { $0 + 1 } ?? trains.count
    }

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
        guard let focusedStationID else { return }

        let timeShiftScope: TimeShiftScope =
            switch scope {
            case .focusedStationOnly: .stationOnly(focusedStationID)
            case .focusedStationAndLater: .stationAndLater(focusedStationID)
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
    func shiftTimes(
        ofTrain trainID: Train.ID,
        by minutes: Int,
        scope: TimeShiftScope
    ) {
        edit("MoveTrain") { route in
            try route.shiftTimes(
                ofTrain: trainID,
                in: timetableID,
                by: minutes,
                scope: scope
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
        let target = handlingTarget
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
        let target = handlingTarget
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

    func handlingTargetContains(_ cell: TimetableCell) -> Bool {
        guard let handlingTarget else { return false }

        return handlingTarget.stationIDs.contains(cell.stationID)
            && handlingTarget.trainIDs.contains(cell.trainID)
    }

    func clearSelectedTimes() {
        edit("ClearTime") { route in
            try clearTimes(
                of: selectedCells,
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
        let index = insertionIndex(of: position)

        var newTrainID: Train.ID?
        edit("InsertTrain") { route in
            newTrainID = try route.insertNewTrain(
                direction: direction,
                at: index,
                in: timetableID
            )
        }
        guard let newTrainID else { return }

        let firstCell = cellOrder.firstCell(of: newTrainID)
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

    var canPaste: Bool {
        switch clipboard.content {
        case let .trains(trainCopy): !trainCopy.trains.isEmpty
        case .stationTimeEntries: selection.cellRange != nil
        case nil: false
        }
    }

    private var selectedTrainsInOrder: [Train] {
        directionTrains.filter { selection.trainIDs.contains($0.id) }
    }

    private var selectedCells: [TimetableCell] {
        guard let range = selection.cellRange else {
            return [selection.focusedCell].compactMap { $0 }
        }

        let rangeCells = cellOrder.cells(in: range) ?? []
        return rangeCells.flatMap { $0 }
    }

    private var handlingTarget: (stationIDs: [Station.ID], trainIDs: Set<Train.ID>)? {
        if let range = selection.cellRange {
            return (
                cellOrder.stationIDs(in: range),
                Set(cellOrder.trainIDs(in: range))
            )
        }
        guard let focusedStationID else { return nil }

        return ([focusedStationID], selection.trainIDs)
    }

    func copy() {
        guard let range = selection.cellRange else {
            clipboard.copyTrains(
                selectedTrainsInOrder,
                stations: document.route.stations
            )
            return
        }

        let cells = cellOrder.cells(in: range)
        guard let cells else { return }

        clipboard.copyStationTimeEntries(stationTimeEntries(of: cells))
    }

    func cut() {
        copy()

        guard let range = selection.cellRange else {
            let cutTrainIDs = Set(selectedTrainsInOrder.map(\.id))
            edit("CutTrains") { route in
                try route.removeTrains(
                    cutTrainIDs,
                    in: timetableID
                )
            }
            return
        }

        let cells = cellOrder.cells(in: range)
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
        case let .trains(trainCopy):
            let index = indexAfterSelection
            let shiftMinutes = trainCopy.shiftMinutesForNextPaste(step: pasteShiftMinutes)
            var pastedIDs: [Train.ID]?
            edit("PasteTrains") { route in
                pastedIDs = try route.pasteTrains(
                    trainCopy.trains,
                    copiedFrom: trainCopy.sourceStations,
                    direction: direction,
                    at: index,
                    in: timetableID,
                    shiftMinutes: shiftMinutes
                )
            }
            if let pastedIDs {
                clipboard.recordTrainPaste()
                selection.selectTrains(Set(pastedIDs))
            }

        case let .stationTimeEntries(entries):
            guard let range = selection.cellRange else { return }

            let entriesByTrainID = entriesByTrainID(
                placing: entries,
                into: range
            )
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

    private func stationTimeEntries(of cells: [[TimetableCell]]) -> [[StationTimeEntry]] {
        let trainsByID = Dictionary(uniqueKeysWithValues: directionTrains.map { ($0.id, $0) })
        return cells.map { rowCells in
            rowCells.map { cell in
                StationTimeEntry(
                    trainsByID[cell.trainID]?.stationTimes[cell.stationID],
                    kind: cell.kind
                )
            }
        }
    }

    private func entriesByTrainID(
        placing entries: [[StationTimeEntry]],
        into range: TimetableCellRange
    ) -> [Train.ID: [StationTimeReference: StationTimeEntry]] {
        let placements = cellOrder.pastePlacements(
            of: entries,
            into: range
        )
        var entriesByTrainID: [Train.ID: [StationTimeReference: StationTimeEntry]] = [:]
        for (cell, entry) in placements {
            let reference = StationTimeReference(
                stationID: cell.stationID,
                kind: cell.kind
            )
            entriesByTrainID[cell.trainID, default: [:]][reference] = entry
        }
        return entriesByTrainID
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

    private func insertionIndex(of position: TrainInsertionPosition) -> Int {
        let trains = directionTrains
        switch position {
        case .afterSelection:
            return indexAfterSelection
        case let .before(trainID):
            let index = trains.firstIndex { $0.id == trainID }
            return index ?? trains.count
        case let .after(trainID):
            let index = trains.firstIndex { $0.id == trainID }
            return index.map { $0 + 1 } ?? trains.count
        case .end:
            return trains.count
        }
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
    case focusedStationOnly
    case focusedStationAndLater
}
