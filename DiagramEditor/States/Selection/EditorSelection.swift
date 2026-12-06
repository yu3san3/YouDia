import DiagramCore
import Observation

@Observable
final class EditorSelection {
    private enum RangeOrigin {
        case train(
            anchorTrainID: Train.ID,
            baseTrainIDs: Set<Train.ID>
        )
        case cell(TimetableCell)
    }

    private(set) var trainIDs: Set<Train.ID> = []
    private(set) var focusedCell: TimetableCell?
    /// 選択から外した列車のこともある。
    private(set) var leadTrainID: Train.ID?

    private var rangeOrigin: RangeOrigin?

    /// 1 つのセルだけを選んだときも値を持つ。
    var cellRange: TimetableCellRange? {
        guard
            case let .cell(anchorCell) = rangeOrigin,
            let focusedCell
        else { return nil }

        return .init(
            anchorCell: anchorCell,
            focusedCell: focusedCell
        )
    }

    func selectTrain(_ trainID: Train.ID?) {
        trainIDs = Set([trainID].compactMap { $0 })
        if focusedCell?.trainID != trainID {
            focusedCell = nil
        }
        leadTrainID = trainID
        rangeOrigin = trainID.map {
            .train(
                anchorTrainID: $0,
                baseTrainIDs: trainIDs
            )
        }
    }

    func selectTrainClearingFocus(_ trainID: Train.ID?) {
        selectTrain(trainID)
        focusedCell = nil
    }

    func toggleTrain(_ trainID: Train.ID) {
        if trainIDs.contains(trainID) {
            trainIDs.remove(trainID)
        } else {
            trainIDs.insert(trainID)
        }
        if let focusedCell, !trainIDs.contains(focusedCell.trainID) {
            self.focusedCell = nil
        }
        leadTrainID = trainID
        rangeOrigin = .train(
            anchorTrainID: trainID,
            baseTrainIDs: trainIDs
        )
    }

    /// セルから選んでいた場合は、そのセルの列車を起点にして、列車の範囲選択に切り替える。
    func extendTrainSelection(
        to trainID: Train.ID,
        in orderedTrainIDs: [Train.ID]
    ) {
        let trainOrigin: (anchorTrainID: Train.ID, baseTrainIDs: Set<Train.ID>)? =
            switch rangeOrigin {
            case let .train(anchorTrainID, baseTrainIDs): (anchorTrainID, baseTrainIDs)
            case let .cell(anchorCell): (anchorCell.trainID, [])
            case nil: nil
            }
        let anchorIndex = trainOrigin.flatMap { orderedTrainIDs.firstIndex(of: $0.anchorTrainID) }
        let targetIndex = orderedTrainIDs.firstIndex(of: trainID)
        if let trainOrigin, let anchorIndex, let targetIndex {
            let range = min(anchorIndex, targetIndex)...max(anchorIndex, targetIndex)
            trainIDs = trainOrigin.baseTrainIDs.union(orderedTrainIDs[range])
            rangeOrigin = .train(
                anchorTrainID: trainOrigin.anchorTrainID,
                baseTrainIDs: trainOrigin.baseTrainIDs
            )
        } else {
            trainIDs.insert(trainID)
            rangeOrigin = .train(
                anchorTrainID: trainID,
                baseTrainIDs: trainIDs
            )
        }
        focusedCell = focusedCell.map { cell in
            .init(
                trainID: trainID,
                stationID: cell.stationID,
                kind: cell.kind
            )
        }
        leadTrainID = trainID
    }

    func extendCellRange(
        to cell: TimetableCell,
        in order: TimetableCellOrder
    ) {
        let candidateAnchorCell: TimetableCell =
            if case let .cell(anchorCell) = rangeOrigin {
                anchorCell
            } else {
                focusedCell ?? cell
            }
        let isAnchorInOrder = order.contains(candidateAnchorCell)
        let anchorCell = isAnchorInOrder ? candidateAnchorCell : cell
        let range = TimetableCellRange(
            anchorCell: anchorCell,
            focusedCell: cell
        )
        trainIDs = Set(order.trainIDs(in: range))
        focusedCell = cell
        leadTrainID = cell.trainID
        rangeOrigin = .cell(anchorCell)
    }

    func selectTrains(_ trainIDs: Set<Train.ID>) {
        self.trainIDs = trainIDs
        focusedCell = nil
        leadTrainID = nil
        rangeOrigin = nil
    }

    func focus(_ cell: TimetableCell?) {
        focusedCell = cell
        trainIDs = Set([cell?.trainID].compactMap { $0 })
        leadTrainID = cell?.trainID
        rangeOrigin = cell.map { .cell($0) }
    }

    func removeMissingTrains(keeping existingTrainIDs: Set<Train.ID>) {
        let remainingTrainIDs = trainIDs.intersection(existingTrainIDs)
        if remainingTrainIDs != trainIDs {
            trainIDs = remainingTrainIDs
        }
        if let focusedCell, !existingTrainIDs.contains(focusedCell.trainID) {
            self.focusedCell = nil
        }
        let isLeadRemoved = leadTrainID.map { !existingTrainIDs.contains($0) } ?? false
        if isLeadRemoved {
            leadTrainID = nil
        }
        rangeOrigin = rangeOrigin.flatMap { origin in
            switch origin {
            case let .train(anchorTrainID, baseTrainIDs):
                guard existingTrainIDs.contains(anchorTrainID) else { return nil }

                return .train(
                    anchorTrainID: anchorTrainID,
                    baseTrainIDs: baseTrainIDs.intersection(existingTrainIDs)
                )

            case let .cell(anchorCell):
                return existingTrainIDs.contains(anchorCell.trainID) ? origin : nil
            }
        }
    }
}

struct TimetableCell: Hashable, Sendable {
    let trainID: Train.ID
    let stationID: Station.ID
    let kind: StationTime.TimeKind

    var stationTimeReference: StationTimeReference {
        .init(
            stationID: stationID,
            kind: kind
        )
    }
}

struct TimetableCellRange: Hashable, Sendable {
    let anchorCell: TimetableCell
    let focusedCell: TimetableCell
}
