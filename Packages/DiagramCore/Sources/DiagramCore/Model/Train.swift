public struct Train: Identifiable, Equatable, Sendable {
    public typealias ID = EntityID<Train>

    public let id: ID
    public var direction: TrainDirection
    public var trainTypeID: TrainType.ID
    public var number: String
    public var name: String
    public var suffixNumber: String
    public var remark: String
    public private(set) var stationTimes: [Station.ID: StationTime]

    public init(
        id: ID = .init(),
        direction: TrainDirection,
        trainTypeID: TrainType.ID,
        number: String = "",
        name: String = "",
        suffixNumber: String = "",
        remark: String = "",
        stationTimes: [Station.ID: StationTime] = [:]
    ) {
        self.id = id
        self.direction = direction
        self.trainTypeID = trainTypeID
        self.number = number
        self.name = name
        self.suffixNumber = suffixNumber
        self.remark = remark
        self.stationTimes = stationTimes
    }

    public func handling(at stationID: Station.ID) -> StationHandling {
        guard let stationTime = stationTimes[stationID] else { return .notOperated }

        return .init(stationTime.handling)
    }

    /// `nil` なら運行なしにする。
    public mutating func setStationTime(
        _ stationTime: StationTime?,
        at stationID: Station.ID
    ) {
        stationTimes[stationID] = stationTime
    }

    /// 運行なしにすると、駅の時刻も消える。
    public mutating func setHandling(
        _ handling: StationHandling,
        at stationID: Station.ID
    ) {
        guard let timeHandling = handling.stationTimeHandling else {
            setStationTime(nil, at: stationID)
            return
        }

        stationTimes[stationID, default: .init(handling: timeHandling)].handling = timeHandling
    }

    /// 運行しない駅に時刻を入れると、停車にする。
    public mutating func setTime(
        _ time: TrainTime?,
        of kind: StationTime.TimeKind,
        at stationID: Station.ID
    ) {
        stationTimes[stationID, default: .init(handling: .stop)].setTime(time, of: kind)
    }

    public func originStationID(in orderedStationIDs: [Station.ID]) -> Station.ID? {
        orderedStationIDs.first { isRunning(at: $0) }
    }

    public func terminalStationID(in orderedStationIDs: [Station.ID]) -> Station.ID? {
        orderedStationIDs.last { isRunning(at: $0) }
    }

    func duplicated() -> Train {
        .init(
            direction: direction,
            trainTypeID: trainTypeID,
            number: number,
            name: name,
            suffixNumber: suffixNumber,
            remark: remark,
            stationTimes: stationTimes
        )
    }

    private func isRunning(at stationID: Station.ID) -> Bool {
        let handling = handling(at: stationID)
        return handling == .stop || handling == .pass
    }
}

public enum StationHandling: CaseIterable, Hashable, Sendable {
    case notOperated
    case stop
    case pass
    case notGoThrough

    init(_ handling: StationTime.Handling) {
        switch handling {
        case .stop: self = .stop
        case .pass: self = .pass
        case .notGoThrough: self = .notGoThrough
        }
    }

    var stationTimeHandling: StationTime.Handling? {
        switch self {
        case .notOperated: nil
        case .stop: .stop
        case .pass: .pass
        case .notGoThrough: .notGoThrough
        }
    }
}
