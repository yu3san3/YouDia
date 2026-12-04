import DiagramCore
import Observation

@Observable
final class TimetableClipboard {
    enum Content {
        case trains(TrainCopy)
        /// 行ごとの配列。
        case stationTimeEntries([[StationTimeEntry]])
    }

    struct TrainCopy {
        let trains: [Train]
        let sourceStations: [Station]
        fileprivate var pasteCount = 0

        func shiftMinutesForNextPaste(step: Int) -> Int {
            step * (pasteCount + 1)
        }
    }

    private(set) var content: Content?

    func copyTrains(
        _ trains: [Train],
        stations: [Station]
    ) {
        content = .trains(
            .init(
                trains: trains,
                sourceStations: stations
            )
        )
    }

    func copyStationTimeEntries(_ entries: [[StationTimeEntry]]) {
        content = .stationTimeEntries(entries)
    }

    func recordTrainPaste() {
        guard case var .trains(trainCopy) = content else { return }

        trainCopy.pasteCount += 1
        content = .trains(trainCopy)
    }
}
