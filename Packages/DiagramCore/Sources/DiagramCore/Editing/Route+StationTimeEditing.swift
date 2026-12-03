extension Route {
    /// 通過と経由なしにすると、駅の時刻を消す。
    public mutating func setHandling(
        _ handling: StationHandling,
        ofTrains trainIDs: Set<Train.ID>,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws {
        for trainID in trainIDs {
            try updateTrain(trainID, in: timetableID) { train in
                Self.setHandling(
                    handling,
                    of: &train,
                    at: stationID
                )
            }
        }
    }

    /// 着と発で駅扱いが異なれば着の駅扱いを採る。通過では、貼らない側の時刻を消す。
    public mutating func pasteStationTimeEntries(
        _ entries: [Train.ID: [StationTimeReference: StationTimeEntry]],
        in timetableID: Timetable.ID
    ) throws {
        for (trainID, trainEntries) in entries {
            let entriesByStationID = Dictionary(grouping: trainEntries) { $0.key.stationID }
            try updateTrain(
                trainID,
                in: timetableID
            ) { train in
                for (stationID, stationEntries) in entriesByStationID {
                    let entryByKind = Dictionary(
                        uniqueKeysWithValues: stationEntries.map { ($0.key.kind, $0.value) }
                    )
                    let handlingEntry = entryByKind[.arrival] ?? entryByKind[.departure]
                    guard let handlingEntry else { continue }

                    let handling = handlingEntry.handling
                    Self.setHandling(
                        handling,
                        of: &train,
                        at: stationID
                    )
                    let canHaveTimes = handling == .stop || handling == .pass
                    guard canHaveTimes else { continue }

                    for (kind, entry) in entryByKind {
                        train.setTime(
                            entry.time,
                            of: kind,
                            at: stationID
                        )
                    }
                }
            }
        }
    }

    public mutating func togglePassAndStop(
        ofTrains trainIDs: Set<Train.ID>,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws {
        for trainID in trainIDs {
            try updateTrain(trainID, in: timetableID) { train in
                let newHandling: StationHandling =
                    train.handling(at: stationID) == .pass ? .stop : .pass
                train.setHandling(newHandling, at: stationID)
            }
        }
    }

    /// 時刻を消す。消す時刻が無い場合と、通過・経由なしの駅では、運行なしにする。
    public mutating func clearTime(
        ofTrain trainID: Train.ID,
        in timetableID: Timetable.ID,
        at stationID: Station.ID,
        kind: StationTime.TimeKind
    ) throws {
        try updateTrain(trainID, in: timetableID) { train in
            let stationTime = train.stationTimes[stationID]
            let hasTimeOfKind = stationTime?.time(of: kind) != nil
            let isStop = stationTime?.handling == .stop
            let canClearOnlyTime = hasTimeOfKind && isStop
            if canClearOnlyTime {
                train.setTime(nil, of: kind, at: stationID)
            } else {
                train.setHandling(.notOperated, at: stationID)
            }
        }
    }

    public mutating func setOrigin(
        ofTrains trainIDs: Set<Train.ID>,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws {
        let route = self
        for trainID in trainIDs {
            try updateTrain(trainID, in: timetableID) { train in
                let orderedStationIDs = route.stationIDs(inOrderOf: train.direction)
                let index = orderedStationIDs.firstIndex(of: stationID)
                guard let index else { throw RouteEditingError.stationNotFound }

                for previousStationID in orderedStationIDs[..<index] {
                    train.setHandling(.notOperated, at: previousStationID)
                }
            }
        }
    }

    public mutating func setTerminal(
        ofTrains trainIDs: Set<Train.ID>,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws {
        let route = self
        for trainID in trainIDs {
            try updateTrain(trainID, in: timetableID) { train in
                let orderedStationIDs = route.stationIDs(inOrderOf: train.direction)
                let index = orderedStationIDs.firstIndex(of: stationID)
                guard let index else { throw RouteEditingError.stationNotFound }

                for laterStationID in orderedStationIDs[(index + 1)...] {
                    train.setHandling(.notOperated, at: laterStationID)
                }
            }
        }
    }

    /// 終着側にあふれた駅時刻は消える。
    public mutating func insertStationTime(
        ofTrain trainID: Train.ID,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws {
        try moveStationTimesAlongRoute(
            ofTrain: trainID,
            in: timetableID,
            from: stationID,
            mode: .insertBlank
        )
    }

    public mutating func deleteStationTime(
        ofTrain trainID: Train.ID,
        in timetableID: Timetable.ID,
        at stationID: Station.ID
    ) throws {
        try moveStationTimesAlongRoute(
            ofTrain: trainID,
            in: timetableID,
            from: stationID,
            mode: .removeCurrent
        )
    }

    private mutating func moveStationTimesAlongRoute(
        ofTrain trainID: Train.ID,
        in timetableID: Timetable.ID,
        from stationID: Station.ID,
        mode: StationTimeMoveMode
    ) throws {
        let route = self
        try updateTrain(trainID, in: timetableID) { train in
            let orderedStationIDs = route.stationIDs(inOrderOf: train.direction)
            let index = orderedStationIDs.firstIndex(of: stationID)
            guard let index else { throw RouteEditingError.stationNotFound }

            let targetStationIDs = Array(orderedStationIDs[index...])
            var stationTimes = targetStationIDs.map { train.stationTimes[$0] }
            switch mode {
            case .insertBlank:
                stationTimes.insert(nil, at: 0)
                stationTimes.removeLast()
            case .removeCurrent:
                stationTimes.removeFirst()
                stationTimes.append(nil)
            }
            for (targetStationID, stationTime) in zip(targetStationIDs, stationTimes) {
                train.setStationTime(stationTime, at: targetStationID)
            }
        }
    }

    public mutating func moveTimesToShownKind(at stationID: Station.ID) throws {
        let station = self.station(with: stationID)
        guard let station else { throw RouteEditingError.stationNotFound }

        let route = self
        updateAllTrains { train in
            guard let stationTime = train.stationTimes[stationID] else { return }

            let orderedStationIDs = route.stationIDs(inOrderOf: train.direction)
            let shownKinds = station.timeFormat.timeKinds(for: train.direction)
            let kindToShow: StationTime.TimeKind? =
                switch station.timeFormat {
                case .arrivalAndDeparture:
                    if train.terminalStationID(in: orderedStationIDs) == stationID {
                        .arrival
                    } else if train.originStationID(in: orderedStationIDs) == stationID {
                        .departure
                    } else {
                        nil
                    }
                case .departure, .arrivalForDown, .arrivalForUp:
                    shownKinds.first
                }
            guard let kindToShow else { return }

            let hiddenKind: StationTime.TimeKind = kindToShow == .arrival ? .departure : .arrival
            let hiddenTime = stationTime.time(of: hiddenKind)
            let isOnlyHiddenTime = stationTime.time(of: kindToShow) == nil && hiddenTime != nil
            guard isOnlyHiddenTime else { return }

            var normalizedStationTime = stationTime
            normalizedStationTime.setTime(hiddenTime, of: kindToShow)
            normalizedStationTime.setTime(nil, of: hiddenKind)
            train.setStationTime(normalizedStationTime, at: stationID)
        }
    }

    private static func setHandling(
        _ handling: StationHandling,
        of train: inout Train,
        at stationID: Station.ID
    ) {
        train.setHandling(
            handling,
            at: stationID
        )
        let shouldClearTimes = handling == .pass || handling == .notGoThrough
        if shouldClearTimes {
            for kind in StationTime.TimeKind.allCases {
                train.setTime(
                    nil,
                    of: kind,
                    at: stationID
                )
            }
        }
    }
}

private enum StationTimeMoveMode {
    case insertBlank
    case removeCurrent
}
