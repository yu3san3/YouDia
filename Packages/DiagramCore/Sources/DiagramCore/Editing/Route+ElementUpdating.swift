extension Route {
    public mutating func updateTrain(
        _ trainID: Train.ID,
        in timetableID: Timetable.ID,
        _ body: (inout Train) throws -> Void
    ) throws {
        try updateTimetable(timetableID) { timetable in
            for direction in TrainDirection.allCases {
                var trains = timetable.trains(for: direction)
                let index = trains.firstIndex(where: { $0.id == trainID })
                guard let index else { continue }

                let direction = trains[index].direction
                try body(&trains[index])
                precondition(trains[index].direction == direction)
                timetable.setTrains(trains, for: direction)
                return
            }
            throw RouteEditingError.trainNotFound
        }
    }

    mutating func updateTimetable(
        _ timetableID: Timetable.ID,
        _ body: (inout Timetable) throws -> Void
    ) throws {
        let index = timetables.firstIndex(where: { $0.id == timetableID })
        guard let index else { throw RouteEditingError.timetableNotFound }

        try body(&timetables[index])
    }

    public mutating func updateStation(
        _ stationID: Station.ID,
        _ body: (inout Station) throws -> Void
    ) throws {
        let index = stations.firstIndex(where: { $0.id == stationID })
        guard let index else { throw RouteEditingError.stationNotFound }

        try body(&stations[index])
    }

    public mutating func updateTrainType(
        _ trainTypeID: TrainType.ID,
        _ body: (inout TrainType) throws -> Void
    ) throws {
        let index = trainTypes.firstIndex(where: { $0.id == trainTypeID })
        guard let index else { throw RouteEditingError.trainTypeNotFound }

        try body(&trainTypes[index])
    }

    mutating func updateAllTrains(_ body: (inout Train) -> Void) {
        for timetableIndex in timetables.indices {
            for trainIndex in timetables[timetableIndex].downTrains.indices {
                body(&timetables[timetableIndex].downTrains[trainIndex])
            }
            for trainIndex in timetables[timetableIndex].upTrains.indices {
                body(&timetables[timetableIndex].upTrains[trainIndex])
            }
        }
    }
}
