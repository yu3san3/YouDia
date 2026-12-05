extension Route {
    public mutating func shiftTimes(
        ofTrain trainID: Train.ID,
        in timetableID: Timetable.ID,
        by minutes: Int,
        scope: TimeShiftScope
    ) throws {
        let route = self
        try updateTrain(trainID, in: timetableID) { train in
            let offset = Duration.seconds(minutes * 60)
            let orderedStationIDs = route.stationIDs(inOrderOf: train.direction)
            switch scope {
            case .wholeTrain:
                train.shiftTimes(
                    by: offset,
                    at: orderedStationIDs
                )

            case let .timeAndLater(reference):
                guard
                    orderedStationIDs.contains(reference.stationID)
                else { throw RouteEditingError.stationNotFound }

                train.shiftTime(
                    by: offset,
                    at: reference
                )
                train.shiftTimes(
                    by: offset,
                    after: reference,
                    orderedStationIDs: orderedStationIDs
                )

            case let .timeAndLaterInStation(reference):
                guard
                    orderedStationIDs.contains(reference.stationID)
                else { throw RouteEditingError.stationNotFound }

                train.shiftTime(
                    by: offset,
                    at: reference
                )
                train.shiftTimesInStation(
                    by: offset,
                    after: reference
                )
            }
        }
    }
}

public enum TimeShiftScope: Hashable, Sendable {
    case wholeTrain
    case timeAndLater(StationTimeReference)
    case timeAndLaterInStation(StationTimeReference)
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

    mutating func shiftTime(
        by offset: Duration,
        at reference: StationTimeReference
    ) {
        let time = stationTimes[reference.stationID]?.time(of: reference.kind)
        guard let time else { return }

        setTime(
            time.adding(offset),
            of: reference.kind,
            at: reference.stationID
        )
    }

    mutating func shiftTimes(
        by offset: Duration,
        after reference: StationTimeReference,
        orderedStationIDs: [Station.ID]
    ) {
        shiftTimesInStation(
            by: offset,
            after: reference
        )

        let laterStationIDs =
            orderedStationIDs
            .drop { $0 != reference.stationID }
            .dropFirst()
        shiftTimes(
            by: offset,
            at: laterStationIDs
        )
    }

    mutating func shiftTimesInStation(
        by offset: Duration,
        after reference: StationTimeReference
    ) {
        let departureFollowsReference = reference.kind == .arrival
        guard departureFollowsReference else { return }

        shiftTime(
            by: offset,
            at: .init(
                stationID: reference.stationID,
                kind: .departure
            )
        )
    }
}
