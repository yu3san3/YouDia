public struct Route: Equatable, Sendable {
    public var name: String
    public var stations: [Station]
    public var trainTypes: [TrainType]
    public var timetables: [Timetable]
    public var diagramStartTime: TrainTime
    public var defaultStationSpacing: DefaultStationSpacing
    public var comment: String

    public init(
        name: String = "",
        stations: [Station] = [],
        trainTypes: [TrainType] = [],
        timetables: [Timetable] = [],
        diagramStartTime: TrainTime = .init(secondsSinceMidnight: 0),
        defaultStationSpacing: DefaultStationSpacing = .standard,
        comment: String = ""
    ) {
        self.name = name
        self.stations = stations
        self.trainTypes = trainTypes
        self.timetables = timetables
        self.diagramStartTime = diagramStartTime
        self.defaultStationSpacing = defaultStationSpacing
        self.comment = comment
    }

    public func stations(inOrderOf direction: TrainDirection) -> [Station] {
        Self.stations(stations, inOrderOf: direction)
    }

    public static func stations(
        _ stations: [Station],
        inOrderOf direction: TrainDirection
    ) -> [Station] {
        switch direction {
        case .down: stations
        case .up: stations.reversed()
        }
    }

    func stationIDs(inOrderOf direction: TrainDirection) -> [Station.ID] {
        stations(inOrderOf: direction).map(\.id)
    }

    public func station(with id: Station.ID) -> Station? {
        stations.first { $0.id == id }
    }

    public func trainType(with id: TrainType.ID) -> TrainType? {
        trainTypes.first { $0.id == id }
    }

    public func timetable(with id: Timetable.ID) -> Timetable? {
        timetables.first { $0.id == id }
    }
}
