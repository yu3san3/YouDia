public struct Timetable: Identifiable, Equatable, Sendable {
    public typealias ID = EntityID<Timetable>

    public let id: ID
    public var name: String
    public var downTrains: [Train]
    public var upTrains: [Train]

    public init(
        id: ID = .init(),
        name: String,
        downTrains: [Train] = [],
        upTrains: [Train] = []
    ) {
        self.id = id
        self.name = name
        self.downTrains = downTrains
        self.upTrains = upTrains
    }

    public var allTrains: [Train] {
        downTrains + upTrains
    }

    public func trains(for direction: TrainDirection) -> [Train] {
        switch direction {
        case .down: downTrains
        case .up: upTrains
        }
    }

    public mutating func setTrains(
        _ trains: [Train],
        for direction: TrainDirection
    ) {
        switch direction {
        case .down: downTrains = trains
        case .up: upTrains = trains
        }
    }

    public func train(with id: Train.ID) -> Train? {
        allTrains.first { $0.id == id }
    }
}
