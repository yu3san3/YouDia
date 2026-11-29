extension Route {
    public mutating func shiftTimes(
        ofTrain trainID: Train.ID,
        in timetableID: Timetable.ID,
        by minutes: Int,
        scope: TimeShiftScope
    ) throws {
        let route = self
        try updateTrain(trainID, in: timetableID) { train in
            let orderedStationIDs = route.stationIDs(inOrderOf: train.direction)
            let targetStationIDs: ArraySlice<Station.ID>
            switch scope {
            case .wholeTrain:
                targetStationIDs = orderedStationIDs[...]
            case let .stationAndLater(stationID):
                let index = orderedStationIDs.firstIndex(of: stationID)
                guard let index else { throw RouteEditingError.stationNotFound }
                targetStationIDs = orderedStationIDs[index...]
            case let .stationOnly(stationID):
                guard
                    orderedStationIDs.contains(stationID)
                else { throw RouteEditingError.stationNotFound }
                targetStationIDs = [stationID]
            }
            train.shiftTimes(
                by: .seconds(minutes * 60),
                at: targetStationIDs
            )
        }
    }
}

public enum TimeShiftScope: Hashable, Sendable {
    case wholeTrain
    case stationAndLater(Station.ID)
    case stationOnly(Station.ID)
}

extension Train {
    mutating func shiftTimes(
        by offset: Duration,
        at stationIDs: some Sequence<Station.ID>
    ) {
        for stationID in stationIDs {
            guard var stationTime = stationTimes[stationID] else { continue }

            stationTime.arrival = stationTime.arrival?.adding(offset)
            stationTime.departure = stationTime.departure?.adding(offset)
            setStationTime(stationTime, at: stationID)
        }
    }
}
