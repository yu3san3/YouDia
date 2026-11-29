import DiagramCore
import Observation

@Observable
final class TrainClipboard {
    private(set) var trains: [Train] = []
    private(set) var sourceStations: [Station] = []
    private var pasteCount = 0

    var hasTrains: Bool { !trains.isEmpty }

    func copy(
        _ trains: [Train],
        stations: [Station]
    ) {
        self.trains = trains
        sourceStations = stations
        pasteCount = 0
    }

    func shiftMinutesForNextPaste(step: Int) -> Int {
        step * (pasteCount + 1)
    }

    func recordPaste() {
        pasteCount += 1
    }
}
