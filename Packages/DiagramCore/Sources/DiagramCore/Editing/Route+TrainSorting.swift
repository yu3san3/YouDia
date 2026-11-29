public enum TrainSortTarget: Sendable {
    case all
    case trains(Set<Train.ID>)
}

extension Route {
    /// 駅扱で並べ替える。停車・通過・経由なし・運行なしの順にし、同じ駅扱では時刻の無い列車を前に、時刻のある列車を時刻順に並べる。
    ///
    /// `target` が `.trains` なら、その列車だけを、元の位置の中で並べ替える。
    public mutating func sortTrainsByHandling(
        at stationID: Station.ID,
        direction: TrainDirection,
        in timetableID: Timetable.ID,
        target: TrainSortTarget
    ) throws {
        let startTime = diagramStartTime
        try sortTrains(
            direction: direction,
            in: timetableID,
            target: target
        ) { lhs, rhs in
            let lhsKey = Self.handlingSortKey(of: lhs, at: stationID, startTime: startTime)
            let rhsKey = Self.handlingSortKey(of: rhs, at: stationID, startTime: startTime)
            return lhsKey < rhsKey
        }
    }

    /// 種別の並び順・列車名・号数・列車番号の順で並べ替える。号数と列車番号は、短いものを前にする。
    public mutating func sortTrainsByTrainType(
        direction: TrainDirection,
        in timetableID: Timetable.ID,
        target: TrainSortTarget
    ) throws {
        let typeIndexByID = Dictionary(
            uniqueKeysWithValues: trainTypes.enumerated().map { ($1.id, $0) }
        )
        try sortTrains(
            direction: direction,
            in: timetableID,
            target: target
        ) { lhs, rhs in
            let lhsKey = (
                typeIndexByID[lhs.trainTypeID] ?? .max,
                lhs.name,
                lhs.suffixNumber.count,
                lhs.suffixNumber,
                lhs.number.count,
                lhs.number
            )
            let rhsKey = (
                typeIndexByID[rhs.trainTypeID] ?? .max,
                rhs.name,
                rhs.suffixNumber.count,
                rhs.suffixNumber,
                rhs.number.count,
                rhs.number
            )
            return lhsKey < rhsKey
        }
    }

    private mutating func sortTrains(
        direction: TrainDirection,
        in timetableID: Timetable.ID,
        target: TrainSortTarget,
        by areInIncreasingOrder: (Train, Train) -> Bool
    ) throws {
        try updateTimetable(timetableID) { timetable in
            var trains = timetable.trains(for: direction)
            let targetIndices = trains.indices.filter { index in
                switch target {
                case .all: true
                case let .trains(trainIDs): trainIDs.contains(trains[index].id)
                }
            }
            let sortedTrains = targetIndices.map { trains[$0] }.enumerated().sorted { lhs, rhs in
                if areInIncreasingOrder(lhs.element, rhs.element) { return true }
                if areInIncreasingOrder(rhs.element, lhs.element) { return false }
                return lhs.offset < rhs.offset
            }
            for (index, sortedTrain) in zip(targetIndices, sortedTrains) {
                trains[index] = sortedTrain.element
            }
            timetable.setTrains(trains, for: direction)
        }
    }

    private static func handlingSortKey(
        of train: Train,
        at stationID: Station.ID,
        startTime: TrainTime
    ) -> (Int, Int, Int64) {
        let handlingOrder =
            switch train.handling(at: stationID) {
            case .stop: 0
            case .pass: 1
            case .notGoThrough: 2
            case .notOperated: 3
            }
        let stationTime = train.stationTimes[stationID]
        let time = stationTime?.departure ?? stationTime?.arrival
        let elapsedSeconds = time.map { $0.elapsed(since: startTime).components.seconds } ?? 0
        return (handlingOrder, time == nil ? 0 : 1, elapsedSeconds)
    }
}
