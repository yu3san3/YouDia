public struct StationSpacing: Equatable, Sendable {
    public static let defaultMinutes = 1

    /// `route.stations` の順に、隣の駅までの間隔。要素数は駅数 - 1。
    public let minutesBetweenStations: [Int]

    /// 起点駅からの間隔の合計。要素数は駅数。
    public var minutesFromFirstStation: [Int] {
        minutesBetweenStations.reduce(into: [0]) { result, minutes in
            result.append(result[result.count - 1] + minutes)
        }
    }

    public init(minutesBetweenStations: [Int]) {
        self.minutesBetweenStations = minutesBetweenStations
    }

    public init(route: Route) {
        let stationIDs = route.stations.map(\.id)
        let sections = zip(stationIDs, stationIDs.dropFirst())
        let trains = route.timetables.flatMap(\.allTrains)

        minutesBetweenStations = sections.map { upperStationID, lowerStationID in
            let runMinutes = trains.compactMap { train in
                switch train.direction {
                case .down:
                    Self.runMinutes(
                        of: train,
                        from: upperStationID,
                        to: lowerStationID
                    )
                case .up:
                    Self.runMinutes(
                        of: train,
                        from: lowerStationID,
                        to: upperStationID
                    )
                }
            }
            return runMinutes.min() ?? Self.defaultMinutes
        }
    }

    private static func runMinutes(
        of train: Train,
        from departureStationID: Station.ID,
        to arrivalStationID: Station.ID
    ) -> Int? {
        let departureStationTime = train.stationTimes[departureStationID]
        let departure = departureStationTime?.departure ?? departureStationTime?.arrival
        let arrivalStationTime = train.stationTimes[arrivalStationID]
        let arrival = arrivalStationTime?.arrival ?? arrivalStationTime?.departure
        guard
            let departure,
            let arrival
        else { return nil }

        let elapsedSeconds = arrival.elapsed(since: departure).components.seconds
        return max(1, Int(elapsedSeconds) / 60)
    }
}
