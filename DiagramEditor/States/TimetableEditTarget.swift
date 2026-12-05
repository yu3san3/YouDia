import DiagramCore

/// 時刻表の選択が、ある時点の路線で指す編集の対象。
///
/// 路線を読まないと決まらない対象だけを扱い、選択だけで決まる値は `EditorSelection` から読む。
/// 作った時点の路線と選択から値を確定させるため、編集で路線や選択が変わったら作り直す。
struct TimetableEditTarget {
    let cellOrder: TimetableCellOrder
    let handlingTarget: HandlingTarget?

    private let cellRange: TimetableCellRange?
    private let focusedCell: TimetableCell?
    private let selectedTrainIDs: Set<Train.ID>
    private let stations: [Station]
    private let direction: TrainDirection
    private let timetable: Timetable?

    private var directionTrains: [Train] { timetable?.trains(for: direction) ?? [] }

    init(
        route: Route,
        timetableID: Timetable.ID,
        direction: TrainDirection,
        selection: EditorSelection
    ) {
        let timetable = route.timetable(with: timetableID)
        let directionTrains = timetable?.trains(for: direction) ?? []
        let cellOrder = TimetableCellOrder(
            stations: route.stations,
            trainIDs: directionTrains.map(\.id),
            direction: direction
        )
        let cellRange = selection.cellRange

        self.cellOrder = cellOrder
        handlingTarget =
            if let cellRange {
                .init(
                    stationIDs: cellOrder.stationIDs(in: cellRange),
                    trainIDs: Set(cellOrder.trainIDs(in: cellRange))
                )
            } else {
                selection.focusedCell.map {
                    .init(
                        stationIDs: [$0.stationID],
                        trainIDs: selection.trainIDs
                    )
                }
            }
        self.cellRange = cellRange
        focusedCell = selection.focusedCell
        selectedTrainIDs = selection.trainIDs
        stations = route.stations
        self.direction = direction
        self.timetable = timetable
    }

    func selectedTrains() -> [Train] {
        directionTrains.filter { selectedTrainIDs.contains($0.id) }
    }

    func selectedTrainsInBothDirections() -> [Train] {
        let allTrains = timetable?.allTrains ?? []
        return allTrains.filter { selectedTrainIDs.contains($0.id) }
    }

    /// 同じ向きの列車を選んでいなければ末尾を返す。
    func indexAfterSelection(in direction: TrainDirection) -> Int {
        let trains = timetable?.trains(for: direction) ?? []
        let lastSelectedIndex = trains.lastIndex { selectedTrainIDs.contains($0.id) }
        return lastSelectedIndex.map { $0 + 1 } ?? trains.count
    }

    /// 行ごとの配列。範囲のセルは多くなりうるため、使う操作でだけ求める。
    func cellsInRange() -> [[TimetableCell]]? {
        cellRange.flatMap(cellOrder.cells(in:))
    }

    func selectedCells() -> [TimetableCell] {
        guard cellRange != nil else {
            return [focusedCell].compactMap { $0 }
        }

        let cellsInRange = cellsInRange() ?? []
        return cellsInRange.flatMap { $0 }
    }

    func keepsSelection(onSecondaryClickAt cell: TimetableCell) -> Bool {
        let isInHandlingTarget = handlingTarget?.contains(cell) ?? false
        let isSelectedTrainWithoutFocus =
            focusedCell == nil
            && selectedTrainIDs.contains(cell.trainID)
        return isInHandlingTarget || isSelectedTrainWithoutFocus
    }

    func insertionIndex(of position: TrainInsertionPosition) -> Int {
        switch position {
        case .afterSelection:
            return indexAfterSelection(in: direction)

        case let .before(trainID):
            let index = directionTrains.firstIndex { $0.id == trainID }
            return index ?? directionTrains.count

        case let .after(trainID):
            let index = directionTrains.firstIndex { $0.id == trainID }
            return index.map { $0 + 1 } ?? directionTrains.count

        case .end:
            return directionTrains.count
        }
    }

    func makeHandlingSummary() -> StationHandlingSummary? {
        guard let handlingTarget else { return nil }

        let stationsByID = Dictionary(uniqueKeysWithValues: stations.map { ($0.id, $0) })
        let targetStations = handlingTarget.stationIDs.compactMap { stationsByID[$0] }
        let allTrains = timetable?.allTrains ?? []
        let targetTrains = allTrains.filter { handlingTarget.trainIDs.contains($0.id) }
        return .init(
            stations: targetStations,
            trains: targetTrains
        )
    }

    func makeStationTimeFieldGroup() -> StationTimeFieldGroup? {
        guard let handlingTarget else { return nil }

        let stationIDs = handlingTarget.stationIDs
        let trainIDs = handlingTarget.trainIDs
        let isSingleStationTime = stationIDs.count == 1 && trainIDs.count == 1
        guard
            isSingleStationTime,
            let stationID = stationIDs.first,
            let trainID = trainIDs.first
        else { return nil }

        let station = stations.first { $0.id == stationID }
        let train = timetable?.train(with: trainID)
        guard
            let station,
            let train
        else { return nil }

        return .init(
            station: station,
            train: train
        )
    }

    /// 行ごとの配列。範囲を選んでいないときは `nil`。
    func stationTimeEntriesInRange() -> [[StationTimeEntry]]? {
        let cells = cellsInRange()
        guard let cells else { return nil }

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

    /// 範囲を選んでいないときは `nil`。
    func entriesByTrainID(
        placing entries: [[StationTimeEntry]]
    ) -> [Train.ID: [StationTimeReference: StationTimeEntry]]? {
        guard let cellRange else { return nil }

        let placements = cellOrder.pastePlacements(
            of: entries,
            into: cellRange
        )
        var entriesByTrainID: [Train.ID: [StationTimeReference: StationTimeEntry]] = [:]
        for (cell, entry) in placements {
            entriesByTrainID[cell.trainID, default: [:]][cell.stationTimeReference] = entry
        }
        return entriesByTrainID
    }

    struct HandlingTarget {
        let stationIDs: [Station.ID]
        let trainIDs: Set<Train.ID>

        func contains(_ cell: TimetableCell) -> Bool {
            stationIDs.contains(cell.stationID)
                && trainIDs.contains(cell.trainID)
        }
    }
}
