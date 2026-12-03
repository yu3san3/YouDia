/// 駅扱いと、着か発のどちらか一方の時刻。
public enum StationTimeEntry: Hashable, Sendable {
    case notOperated
    case notGoThrough
    case pass(TrainTime?)
    case stop(TrainTime?)

    public init(
        _ stationTime: StationTime?,
        kind: StationTime.TimeKind
    ) {
        guard let stationTime else {
            self = .notOperated
            return
        }

        let time = stationTime.time(of: kind)
        switch stationTime.handling {
        case .stop: self = .stop(time)
        case .pass: self = .pass(time)
        case .notGoThrough: self = .notGoThrough
        }
    }

    var handling: StationHandling {
        switch self {
        case .notOperated: .notOperated
        case .notGoThrough: .notGoThrough
        case .pass: .pass
        case .stop: .stop
        }
    }

    var time: TrainTime? {
        switch self {
        case .notOperated, .notGoThrough: nil
        case let .pass(time), let .stop(time): time
        }
    }
}
