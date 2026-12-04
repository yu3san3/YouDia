import DiagramCore

/// 時刻表の、列車の列と駅の着発の行の、画面上の並び。
struct TimetableCellOrder: Sendable {
    let trainIDs: [Train.ID]
    let rows: [StationTimeReference]

    init(
        stations: [Station],
        trainIDs: [Train.ID],
        direction: TrainDirection
    ) {
        self.trainIDs = trainIDs
        let orderedStations = Route.stations(
            stations,
            inOrderOf: direction
        )
        self.rows = orderedStations.flatMap { station in
            station.timeFormat.timeKinds(for: direction).map { kind in
                StationTimeReference(
                    stationID: station.id,
                    kind: kind
                )
            }
        }
    }

    func contains(_ cell: TimetableCell) -> Bool {
        position(of: cell) != nil
    }

    func firstCell(of trainID: Train.ID) -> TimetableCell? {
        rows.first.map { row in
            .init(
                trainID: trainID,
                stationID: row.stationID,
                kind: row.kind
            )
        }
    }

    func cell(
        movedFrom cell: TimetableCell,
        by move: CellMove
    ) -> TimetableCell? {
        let position = position(of: cell)
        guard let position else { return nil }

        let (newColumnIndex, newRowIndex) =
            switch move {
            case .up: (position.columnIndex, position.rowIndex - 1)
            case .down: (position.columnIndex, position.rowIndex + 1)
            case .left: (position.columnIndex - 1, position.rowIndex)
            case .right: (position.columnIndex + 1, position.rowIndex)
            }
        return self.cell(
            columnIndex: newColumnIndex,
            rowIndex: newRowIndex
        )
    }

    /// 行ごとの配列を返す。矩形の端のセルが表に無ければ `nil` を返す。
    func cells(in range: TimetableCellRange) -> [[TimetableCell]]? {
        let bounds = bounds(of: range)
        guard let bounds else { return nil }

        return bounds.rowIndices.map { rowIndex in
            bounds.columnIndices.compactMap { columnIndex in
                cell(
                    columnIndex: columnIndex,
                    rowIndex: rowIndex
                )
            }
        }
    }

    func trainIDs(in range: TimetableCellRange) -> [Train.ID] {
        let bounds = bounds(of: range)
        guard let bounds else { return [] }

        return Array(trainIDs[bounds.columnIndices])
    }

    /// 着と発の両方が矩形に入る駅も 1 つにまとめる。
    func stationIDs(in range: TimetableCellRange) -> [Station.ID] {
        let bounds = bounds(of: range)
        guard let bounds else { return [] }

        return rows[bounds.rowIndices].reduce(into: []) { stationIDs, row in
            if stationIDs.last != row.stationID {
                stationIDs.append(row.stationID)
            }
        }
    }

    /// 矩形の左上から貼る。矩形が `values` の大きさの整数倍なら繰り返して埋め、そうでなければ 1 回だけ貼る。表の外にはみ出した値は捨てる。
    func pastePlacements<Value>(
        of values: [[Value]],
        into range: TimetableCellRange
    ) -> [TimetableCell: Value] {
        let bounds = bounds(of: range)
        let valueRowCount = values.count
        let valueColumnCount = values.first?.count ?? 0
        let hasValues = valueRowCount > 0 && valueColumnCount > 0
        guard
            let bounds,
            hasValues
        else { return [:] }

        let selectedRowCount = bounds.rowIndices.count
        let selectedColumnCount = bounds.columnIndices.count
        let fillsSelectionByRepeating =
            selectedRowCount.isMultiple(of: valueRowCount)
            && selectedColumnCount.isMultiple(of: valueColumnCount)
        let rowCount = fillsSelectionByRepeating ? selectedRowCount : valueRowCount
        let columnCount = fillsSelectionByRepeating ? selectedColumnCount : valueColumnCount

        var placements: [TimetableCell: Value] = [:]
        for rowOffset in 0..<rowCount {
            for columnOffset in 0..<columnCount {
                let cell = cell(
                    columnIndex: bounds.columnIndices.lowerBound + columnOffset,
                    rowIndex: bounds.rowIndices.lowerBound + rowOffset
                )
                guard let cell else { continue }

                placements[cell] =
                    values[rowOffset % valueRowCount][columnOffset % valueColumnCount]
            }
        }
        return placements
    }

    private func position(of cell: TimetableCell) -> (columnIndex: Int, rowIndex: Int)? {
        let columnIndex = trainIDs.firstIndex(of: cell.trainID)
        let reference = StationTimeReference(
            stationID: cell.stationID,
            kind: cell.kind
        )
        let rowIndex = rows.firstIndex(of: reference)
        guard
            let columnIndex,
            let rowIndex
        else { return nil }

        return (columnIndex, rowIndex)
    }

    private func bounds(of range: TimetableCellRange) -> CellBounds? {
        let anchorPosition = position(of: range.anchorCell)
        let focusedPosition = position(of: range.focusedCell)
        guard
            let anchorPosition,
            let focusedPosition
        else { return nil }

        let columnIndices = [anchorPosition.columnIndex, focusedPosition.columnIndex].sorted()
        let rowIndices = [anchorPosition.rowIndex, focusedPosition.rowIndex].sorted()
        return .init(
            columnIndices: columnIndices[0]...columnIndices[1],
            rowIndices: rowIndices[0]...rowIndices[1]
        )
    }

    private func cell(
        columnIndex: Int,
        rowIndex: Int
    ) -> TimetableCell? {
        let isColumnInRange = trainIDs.indices.contains(columnIndex)
        let isRowInRange = rows.indices.contains(rowIndex)
        guard
            isColumnInRange,
            isRowInRange
        else { return nil }

        let row = rows[rowIndex]
        return .init(
            trainID: trainIDs[columnIndex],
            stationID: row.stationID,
            kind: row.kind
        )
    }
}

extension TimetableCellOrder {
    enum CellMove {
        case up
        case down
        case left
        case right
    }

    private struct CellBounds {
        let columnIndices: ClosedRange<Int>
        let rowIndices: ClosedRange<Int>
    }
}
