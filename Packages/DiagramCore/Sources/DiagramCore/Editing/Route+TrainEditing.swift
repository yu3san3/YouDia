import Foundation

extension Route {
    /// 列車を `index` の位置に足す。種別は最初の種別にする。
    @discardableResult
    public mutating func insertNewTrain(
        direction: TrainDirection,
        at index: Int,
        in timetableID: Timetable.ID
    ) throws -> Train.ID {
        guard
            let trainTypeID = trainTypes.first?.id
        else { throw RouteEditingError.trainTypeNotFound }

        let train = Train(
            direction: direction,
            trainTypeID: trainTypeID
        )
        try insertTrains(
            [train],
            direction: direction,
            at: index,
            in: timetableID
        )
        return train.id
    }

    mutating func insertTrains(
        _ trains: [Train],
        direction: TrainDirection,
        at index: Int,
        in timetableID: Timetable.ID
    ) throws {
        precondition(trains.allSatisfy { $0.direction == direction })

        try updateTimetable(timetableID) { timetable in
            var directionTrains = timetable.trains(for: direction)
            let clampedIndex = min(max(index, 0), directionTrains.count)
            directionTrains.insert(contentsOf: trains, at: clampedIndex)
            timetable.setTrains(directionTrains, for: direction)
        }
    }

    public mutating func removeTrains(
        _ trainIDs: Set<Train.ID>,
        in timetableID: Timetable.ID
    ) throws {
        try updateTimetable(timetableID) { timetable in
            timetable.downTrains.removeAll { trainIDs.contains($0.id) }
            timetable.upTrains.removeAll { trainIDs.contains($0.id) }
        }
    }

    /// 列車を、元の並びを保ったまま移す。`destination` は移す前の並びでの位置。
    public mutating func moveTrains(
        _ trainIDs: Set<Train.ID>,
        direction: TrainDirection,
        toOffset destination: Int,
        in timetableID: Timetable.ID
    ) throws {
        try updateTimetable(timetableID) { timetable in
            var directionTrains = timetable.trains(for: direction)
            let sourceIndices = IndexSet(
                directionTrains.indices.filter { trainIDs.contains(directionTrains[$0].id) }
            )
            let clampedDestination = min(
                max(
                    destination,
                    0
                ),
                directionTrains.count
            )
            directionTrains.move(
                fromOffsets: sourceIndices,
                toOffset: clampedDestination
            )
            timetable.setTrains(directionTrains, for: direction)
        }
    }

    @discardableResult
    public mutating func duplicateTrains(
        _ trainIDs: Set<Train.ID>,
        in timetableID: Timetable.ID
    ) throws -> Set<Train.ID> {
        var duplicateIDs: Set<Train.ID> = []
        try updateTimetable(timetableID) { timetable in
            for direction in TrainDirection.allCases {
                let trains = timetable.trains(for: direction).flatMap { train in
                    guard trainIDs.contains(train.id) else { return [train] }

                    let duplicate = train.duplicated()
                    duplicateIDs.insert(duplicate.id)
                    return [train, duplicate]
                }
                timetable.setTrains(trains, for: direction)
            }
        }
        return duplicateIDs
    }

    /// 時刻は、`sourceStations` の駅をこの路線の駅へ、同じ ID か同じ名前で対応させて移す。同じ名前の駅が複数あるときは、出現の順番どうしで対応させる。対応する駅が無い時刻は捨てる。種別がこの路線に無い列車は、最初の種別にする。時刻は `shiftMinutes` 分ずらす。
    @discardableResult
    public mutating func pasteTrains(
        _ trains: [Train],
        copiedFrom sourceStations: [Station],
        direction: TrainDirection,
        at index: Int,
        in timetableID: Timetable.ID,
        shiftMinutes: Int
    ) throws -> [Train.ID] {
        guard
            let fallbackTrainTypeID = trainTypes.first?.id
        else { throw RouteEditingError.trainTypeNotFound }

        let targetStationIDs = Set(stations.map(\.id))
        let targetStationIDBySourceID = sameNameStationIDBySourceID(of: sourceStations)

        let pastedTrains = trains.map { sourceTrain in
            var train = Train(
                direction: direction,
                trainTypeID: trainType(with: sourceTrain.trainTypeID)?.id ?? fallbackTrainTypeID,
                number: sourceTrain.number,
                name: sourceTrain.name,
                suffixNumber: sourceTrain.suffixNumber,
                remark: sourceTrain.remark
            )
            for (sourceStationID, stationTime) in sourceTrain.stationTimes {
                let targetStationID =
                    targetStationIDs.contains(sourceStationID)
                    ? sourceStationID
                    : targetStationIDBySourceID[sourceStationID]
                guard let targetStationID else { continue }

                train.setStationTime(stationTime, at: targetStationID)
            }
            train.shiftTimes(
                by: .seconds(shiftMinutes * 60),
                at: Array(train.stationTimes.keys)
            )
            return train
        }
        try insertTrains(
            pastedTrains,
            direction: direction,
            at: index,
            in: timetableID
        )
        return pastedTrains.map(\.id)
    }

    private func sameNameStationIDBySourceID(
        of sourceStations: [Station]
    ) -> [Station.ID: Station.ID] {
        let targetStationIDsByName = Dictionary(grouping: stations, by: \.name)
            .mapValues { $0.map(\.id) }
        var sourceOccurrenceCountByName: [String: Int] = [:]
        var targetStationIDBySourceID: [Station.ID: Station.ID] = [:]
        for sourceStation in sourceStations {
            let occurrence = sourceOccurrenceCountByName[sourceStation.name, default: 0]
            sourceOccurrenceCountByName[sourceStation.name] = occurrence + 1
            let sameNameTargetStationIDs = targetStationIDsByName[sourceStation.name] ?? []
            if sameNameTargetStationIDs.indices.contains(occurrence) {
                targetStationIDBySourceID[sourceStation.id] = sameNameTargetStationIDs[occurrence]
            }
        }
        return targetStationIDBySourceID
    }
}
