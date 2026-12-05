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
