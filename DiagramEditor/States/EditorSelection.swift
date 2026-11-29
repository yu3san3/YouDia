import DiagramCore
import Observation

@Observable
final class EditorSelection {
    private struct RangeOrigin {
        let anchorTrainID: Train.ID
        let baseTrainIDs: Set<Train.ID>
    }

    private(set) var trainIDs: Set<Train.ID> = []
    private(set) var focusedCell: TimetableCell?
    /// 選択から外した列車のこともある。
    private(set) var leadTrainID: Train.ID?

    private var rangeOrigin: RangeOrigin?

    func selectTrain(_ trainID: Train.ID?) {
        trainIDs = Set([trainID].compactMap { $0 })
        if focusedCell?.trainID != trainID {
            focusedCell = nil
        }
        leadTrainID = trainID
        rangeOrigin = trainID.map {
            .init(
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
        rangeOrigin = .init(
            anchorTrainID: trainID,
            baseTrainIDs: trainIDs
        )
    }

    func extendSelection(
        to trainID: Train.ID,
        in orderedTrainIDs: [Train.ID]
    ) {
        let anchorIndex = rangeOrigin.flatMap { orderedTrainIDs.firstIndex(of: $0.anchorTrainID) }
        let targetIndex = orderedTrainIDs.firstIndex(of: trainID)
        if let rangeOrigin, let anchorIndex, let targetIndex {
            let range = min(anchorIndex, targetIndex)...max(anchorIndex, targetIndex)
            trainIDs = rangeOrigin.baseTrainIDs.union(orderedTrainIDs[range])
        } else {
            trainIDs.insert(trainID)
            rangeOrigin = .init(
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
        rangeOrigin = cell.map {
            .init(
                anchorTrainID: $0.trainID,
                baseTrainIDs: trainIDs
            )
        }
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
            guard existingTrainIDs.contains(origin.anchorTrainID) else { return nil }

            return .init(
                anchorTrainID: origin.anchorTrainID,
                baseTrainIDs: origin.baseTrainIDs.intersection(existingTrainIDs)
            )
        }
    }
}

struct TimetableCell: Hashable, Sendable {
    let trainID: Train.ID
    let stationID: Station.ID
    let kind: StationTime.TimeKind

    static func first(
        of trainID: Train.ID,
        stations: [Station],
        direction: TrainDirection
    ) -> TimetableCell? {
        let orderedStations = Route.stations(
            stations,
            inOrderOf: direction
        )
        let firstStation = orderedStations.first
        let firstKind = firstStation?.timeFormat.timeKinds(for: direction).first
        guard
            let firstStation,
            let firstKind
        else { return nil }

        return .init(
            trainID: trainID,
            stationID: firstStation.id,
            kind: firstKind
        )
    }
}
