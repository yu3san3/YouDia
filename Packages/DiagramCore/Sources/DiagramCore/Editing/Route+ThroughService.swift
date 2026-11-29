extension Route {
    /// つないだ相手の列車は消える。
    ///
    /// 相手は、時刻表で右にある列車のうち、同じ種別で、`stationID` を始発とし、発時刻が着時刻から 12 時間以内の、最も左の列車にする。
    @discardableResult
    public mutating func joinTrain(
        _ trainID: Train.ID,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws -> Train.ID {
        let timetable = self.timetable(with: timetableID)
        guard let timetable else { throw RouteEditingError.timetableNotFound }
        let allTrains = timetable.allTrains
        let train = allTrains.first(where: { $0.id == trainID })
        guard let train else { throw RouteEditingError.trainNotFound }

        let orderedStationIDs = stationIDs(inOrderOf: train.direction)
        let terminalStationID = train.terminalStationID(in: orderedStationIDs)
        guard terminalStationID == stationID else { throw RouteEditingError.cannotJoinTrain }

        let trains = timetable.trains(for: train.direction)
        let trainIndex = trains.firstIndex { $0.id == trainID } ?? trains.endIndex
        let arrivalStationTime = train.stationTimes[stationID]
        let arrival = arrivalStationTime?.arrival ?? arrivalStationTime?.departure
        let partner = trains[(trainIndex + 1)...].first { candidate in
            let candidateStationTime = candidate.stationTimes[stationID]
            let departure = candidateStationTime?.departure ?? candidateStationTime?.arrival
            let canConnectAsSameService =
                switch (arrival, departure) {
                case let (arrival?, departure?):
                    departure.elapsed(since: arrival) <= .seconds(12 * 3600)
                default: true
                }
            let isSameTrainType = candidate.trainTypeID == train.trainTypeID
            let candidateOriginStationID = candidate.originStationID(in: orderedStationIDs)
            let startsAtStation = candidateOriginStationID == stationID
            return isSameTrainType
                && startsAtStation
                && canConnectAsSameService
        }
        guard let partner else { throw RouteEditingError.cannotJoinTrain }

        let partnerStationTime = partner.stationTimes[stationID]
        let joiningStationIndex = orderedStationIDs.firstIndex(of: stationID)
        guard let joiningStationIndex else { throw RouteEditingError.stationNotFound }
        let laterStationIDs = orderedStationIDs[(joiningStationIndex + 1)...]
        var joinedTrain = train
        for laterStationID in laterStationIDs {
            joinedTrain.setStationTime(
                partner.stationTimes[laterStationID],
                at: laterStationID
            )
        }
        joinedTrain.setStationTime(
            .init(
                handling: .stop,
                arrival: arrival,
                departure: partnerStationTime?.departure ?? partnerStationTime?.arrival
            ),
            at: stationID
        )

        try updateTimetable(timetableID) { timetable in
            var trains = timetable.trains(for: train.direction)
            trains.removeAll { $0.id == partner.id }
            if let index = trains.firstIndex(where: { $0.id == trainID }) {
                trains[index] = joinedTrain
            }
            timetable.setTrains(trains, for: train.direction)
        }
        return trainID
    }

    /// 分ける駅の着時刻は前の列車に、発時刻は後の列車に渡す。片方しか無ければ、両方の列車に同じ時刻を渡す。
    @discardableResult
    public mutating func splitTrain(
        _ trainID: Train.ID,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws -> Train.ID {
        let route = self
        var newTrainID: Train.ID?
        try updateTimetable(timetableID) { timetable in
            for direction in TrainDirection.allCases {
                var trains = timetable.trains(for: direction)
                let index = trains.firstIndex(where: { $0.id == trainID })
                guard let index else { continue }

                let train = trains[index]
                let orderedStationIDs = route.stationIDs(inOrderOf: direction)
                let stationTime = train.stationTimes[stationID]
                let isOriginOrTerminal =
                    train.originStationID(in: orderedStationIDs) == stationID
                    || train.terminalStationID(in: orderedStationIDs) == stationID
                let hasTime = stationTime?.arrival != nil || stationTime?.departure != nil
                let stationIndex = orderedStationIDs.firstIndex(of: stationID)
                guard
                    let stationTime,
                    let stationIndex,
                    !isOriginOrTerminal,
                    hasTime
                else { throw RouteEditingError.cannotSplitTrain }

                var firstTrain = train
                var secondTrain = train.duplicated()
                for laterStationID in orderedStationIDs[(stationIndex + 1)...] {
                    firstTrain.setStationTime(nil, at: laterStationID)
                }
                for earlierStationID in orderedStationIDs[..<stationIndex] {
                    secondTrain.setStationTime(nil, at: earlierStationID)
                }
                firstTrain.setStationTime(
                    .init(
                        handling: .stop,
                        arrival: stationTime.arrival ?? stationTime.departure
                    ),
                    at: stationID
                )
                secondTrain.setStationTime(
                    .init(
                        handling: .stop,
                        departure: stationTime.departure ?? stationTime.arrival
                    ),
                    at: stationID
                )

                trains[index] = firstTrain
                trains.insert(secondTrain, at: index + 1)
                timetable.setTrains(trains, for: direction)
                newTrainID = secondTrain.id
                return
            }
            throw RouteEditingError.trainNotFound
        }
        guard let newTrainID else { throw RouteEditingError.trainNotFound }

        return newTrainID
    }
}
