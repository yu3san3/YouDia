import DiagramCore

struct StationHandlingSummary: Equatable {
    let stationNames: [String]
    let commonHandling: StationHandling?
    private let handlings: Set<StationHandling>

    init?(
        stations: [Station],
        trains: [Train]
    ) {
        let hasStations = !stations.isEmpty
        let hasTrains = !trains.isEmpty
        guard
            hasStations,
            hasTrains
        else { return nil }

        let handlings = Set(
            stations.flatMap { station in
                trains.map { $0.handling(at: station.id) }
            }
        )
        stationNames = stations.map(\.name)
        self.handlings = handlings
        commonHandling = handlings.count == 1 ? handlings.first : nil
    }

    func coverage(of handling: StationHandling) -> HandlingCoverage {
        if !handlings.contains(handling) {
            .noTarget
        } else if commonHandling == handling {
            .everyTarget
        } else {
            .someTargets
        }
    }

    enum HandlingCoverage {
        case everyTarget
        case someTargets
        case noTarget
    }
}
