extension Route {
    /// `source` に時刻の無い列車は変えない。
    public mutating func copyTimes(
        ofTrains trainIDs: Set<Train.ID>,
        in timetableID: Timetable.ID,
        from source: StationTimeReference,
        to target: StationTimeReference,
        addingMinutes minutes: Int
    ) throws {
        for trainID in trainIDs {
            try updateTrain(trainID, in: timetableID) { train in
                let sourceTime = train.stationTimes[source.stationID]?.time(of: source.kind)
                guard let sourceTime else { return }

                train.setTime(
                    sourceTime.adding(minutes: minutes),
                    of: target.kind,
                    at: target.stationID
                )
            }
        }
    }
}

public struct StationTimeReference: Hashable, Sendable {
    public let stationID: Station.ID
    public let kind: StationTime.TimeKind

    public init(
        stationID: Station.ID,
        kind: StationTime.TimeKind
    ) {
        self.stationID = stationID
        self.kind = kind
    }
}
