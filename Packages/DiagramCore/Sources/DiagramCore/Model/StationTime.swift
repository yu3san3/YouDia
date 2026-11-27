/// 運行しない駅は、`Train.stationTimes` にキーを持たない。
public struct StationTime: Equatable, Sendable {
    public var handling: Handling
    public var arrival: TrainTime?
    public var departure: TrainTime?

    public init(
        handling: Handling,
        arrival: TrainTime? = nil,
        departure: TrainTime? = nil
    ) {
        self.handling = handling
        self.arrival = arrival
        self.departure = departure
    }

    public func time(of kind: TimeKind) -> TrainTime? {
        switch kind {
        case .arrival: arrival
        case .departure: departure
        }
    }

    public mutating func setTime(
        _ time: TrainTime?,
        of kind: TimeKind
    ) {
        switch kind {
        case .arrival: arrival = time
        case .departure: departure = time
        }
    }
}

extension StationTime {
    public enum Handling: CaseIterable, Hashable, Sendable {
        case stop
        case pass
        case notGoThrough
    }

    public enum TimeKind: CaseIterable, Hashable, Sendable {
        case arrival
        case departure
    }
}
