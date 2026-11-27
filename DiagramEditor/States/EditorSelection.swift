import DiagramCore
import Observation

@Observable
final class EditorSelection {
    private(set) var trainIDs: Set<Train.ID> = []
    private(set) var focusedCell: TimetableCell?

    func selectTrain(_ trainID: Train.ID?) {
        trainIDs = Set([trainID].compactMap { $0 })
        if focusedCell?.trainID != trainID {
            focusedCell = nil
        }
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
    }

    func selectTrains(_ trainIDs: Set<Train.ID>) {
        self.trainIDs = trainIDs
        focusedCell = nil
    }

    func focus(_ cell: TimetableCell?) {
        focusedCell = cell
        trainIDs = Set([cell?.trainID].compactMap { $0 })
    }

    func removeMissingTrains(keeping existingTrainIDs: Set<Train.ID>) {
        let remainingTrainIDs = trainIDs.intersection(existingTrainIDs)
        if remainingTrainIDs != trainIDs {
            trainIDs = remainingTrainIDs
        }
        if let focusedCell, !existingTrainIDs.contains(focusedCell.trainID) {
            self.focusedCell = nil
        }
    }
}

struct TimetableCell: Hashable, Sendable {
    let trainID: Train.ID
    let stationID: Station.ID
    let kind: StationTime.TimeKind
}
