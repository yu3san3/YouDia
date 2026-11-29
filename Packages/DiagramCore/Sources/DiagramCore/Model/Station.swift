public struct Station: Identifiable, Equatable, Sendable {
    public typealias ID = EntityID<Station>

    public let id: ID
    public var name: String
    public var timeFormat: TimeFormat
    public var scale: Scale
    public var hasBoundaryLine: Bool
    public var downTrainInfoDisplay: TrainInfoDisplay
    public var upTrainInfoDisplay: TrainInfoDisplay

    public init(
        id: ID = .init(),
        name: String,
        timeFormat: TimeFormat = .departure,
        scale: Scale = .normal,
        hasBoundaryLine: Bool = false,
        downTrainInfoDisplay: TrainInfoDisplay = .anytime,
        upTrainInfoDisplay: TrainInfoDisplay = .anytime
    ) {
        self.id = id
        self.name = name
        self.timeFormat = timeFormat
        self.scale = scale
        self.hasBoundaryLine = hasBoundaryLine
        self.downTrainInfoDisplay = downTrainInfoDisplay
        self.upTrainInfoDisplay = upTrainInfoDisplay
    }
}

extension Station {
    public enum TimeFormat: CaseIterable, Hashable, Sendable {
        case departure
        case arrivalAndDeparture
        /// 下り列車は着時刻、上り列車は発時刻を出す
        case arrivalForDown
        /// 上り列車は着時刻、下り列車は発時刻を出す
        case arrivalForUp

        public func timeKinds(for direction: TrainDirection) -> [StationTime.TimeKind] {
            switch self {
            case .departure: [.departure]
            case .arrivalAndDeparture: [.arrival, .departure]
            case .arrivalForDown: [direction == .down ? .arrival : .departure]
            case .arrivalForUp: [direction == .up ? .arrival : .departure]
            }
        }
    }

    public enum Scale: CaseIterable, Hashable, Sendable {
        case normal
        case major
    }

    public enum TrainInfoDisplay: CaseIterable, Hashable, Sendable {
        case anytime
        case never
    }
}
