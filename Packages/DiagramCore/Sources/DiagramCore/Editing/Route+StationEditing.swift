import Foundation

extension Route {
    public mutating func insertStation(
        _ station: Station,
        at index: Int
    ) {
        let insertionIndex = min(max(index, 0), stations.count)
        let hasNeighbors = insertionIndex > 0 && insertionIndex < stations.count
        let neighborIDs =
            hasNeighbors ? (stations[insertionIndex - 1].id, stations[insertionIndex].id) : nil
        stations.insert(station, at: insertionIndex)
        guard let (previousStationID, nextStationID) = neighborIDs else { return }

        updateAllTrains { train in
            let neighborTimes = [
                train.stationTimes[previousStationID],
                train.stationTimes[nextStationID],
            ]
            let neighborHandlings = neighborTimes.compactMap { $0?.handling }
            guard neighborHandlings.count == neighborTimes.count else { return }

            let goesThrough = !neighborHandlings.contains(.notGoThrough)
            train.setStationTime(
                .init(handling: goesThrough ? .pass : .notGoThrough),
                at: station.id
            )
        }
    }

    /// 駅を消すと、全列車の時刻からも、消した駅の分が消える。
    public mutating func removeStations(_ stationIDs: Set<Station.ID>) {
        stations.removeAll { stationIDs.contains($0.id) }
        updateAllTrains { train in
            for stationID in stationIDs {
                train.setStationTime(nil, at: stationID)
            }
        }
    }

    /// 端を越える場合は何もしない。
    public mutating func moveStations(
        _ stationIDs: Set<Station.ID>,
        by offset: Int
    ) {
        let indices = IndexSet(stations.indices.filter { stationIDs.contains(stations[$0].id) })
        stations.move(at: indices, by: offset)
    }
}

extension Route {
    /// 駅の順序を逆にし、下り列車と上り列車を入れ替える。
    public mutating func reverseStations() {
        stations = stations.reversed().map { station in
            var station = station
            switch station.timeFormat {
            case .arrivalForDown: station.timeFormat = .arrivalForUp
            case .arrivalForUp: station.timeFormat = .arrivalForDown
            case .departure, .arrivalAndDeparture: break
            }
            (station.downTrainInfoDisplay, station.upTrainInfoDisplay) = (
                station.upTrainInfoDisplay, station.downTrainInfoDisplay
            )
            return station
        }
        timetables = timetables.map { timetable in
            var timetable = timetable
            let reverseDirection = { (train: Train) -> Train in
                var train = train
                train.direction = train.direction == .down ? .up : .down
                return train
            }
            (timetable.downTrains, timetable.upTrains) = (
                timetable.upTrains.map(reverseDirection),
                timetable.downTrains.map(reverseDirection)
            )
            return timetable
        }
    }
}
