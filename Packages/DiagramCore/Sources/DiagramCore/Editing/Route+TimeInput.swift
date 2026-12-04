import Foundation

extension Route {
    /// 空文字列なら、その時刻を消す。経由なしの駅に時刻を入れると、停車にする。
    ///
    /// 入っていた時刻を変えると、その列車のあとの時刻も同じだけずらす。着時刻を変えたときは、同じ駅の発時刻もずらす。
    ///
    /// 受け付ける形は `1023`・`923`・`10:23` と、分 2 桁の `23` である。
    public mutating func enterTime(
        _ text: String,
        ofTrain trainID: Train.ID,
        in timetableID: Timetable.ID,
        at stationID: Station.ID,
        kind: StationTime.TimeKind
    ) throws {
        let route = self
        try updateTrain(trainID, in: timetableID) { train in
            let trimmedText = text.trimmingCharacters(in: .whitespaces)
            guard !trimmedText.isEmpty else {
                guard var stationTime = train.stationTimes[stationID] else { return }

                stationTime.setTime(nil, of: kind)
                train.setStationTime(stationTime, at: stationID)
                return
            }

            let previousTime = Self.previousTime(
                of: train,
                before: stationID,
                kind: kind,
                in: route
            )
            let time = try Self.parseTime(
                trimmedText,
                previousTime: previousTime
            )
            let oldTime = train.stationTimes[stationID]?.time(of: kind)
            if train.handling(at: stationID) == .notGoThrough {
                train.setHandling(.stop, at: stationID)
            }
            train.setTime(
                time,
                of: kind,
                at: stationID
            )

            guard let oldTime else { return }

            let displayedOldTime = TrainTime(
                secondsSinceMidnight: oldTime.secondsSinceMidnight - oldTime.second
            )
            let offset = time.elapsed(since: displayedOldTime)
            let isArrivalChanged = kind == .arrival
            let departureTimeAtStation =
                isArrivalChanged ? train.stationTimes[stationID]?.departure : nil
            if let departureTimeAtStation {
                train.setTime(
                    departureTimeAtStation.adding(offset),
                    of: .departure,
                    at: stationID
                )
            }

            let laterStationIDs = route.stationIDs(inOrderOf: train.direction)
                .drop { $0 != stationID }
                .dropFirst()
            train.shiftTimes(
                by: offset,
                at: laterStationIDs
            )
        }
    }

    private static func parseTime(
        _ text: String,
        previousTime: TrainTime?
    ) throws -> TrainTime {
        let digits = text.filter { $0 != ":" }
        let isDigitsOnly =
            !digits.isEmpty
            && digits.allSatisfy { $0.isASCII && $0.isNumber }
        guard isDigitsOnly else { throw RouteEditingError.invalidTimeInput(text) }

        if digits.count == 2 {
            let minute = Int(digits)
            guard
                let previousTime,
                let minute,
                minute < 60
            else { throw RouteEditingError.invalidTimeInput(text) }

            let candidate = TrainTime(
                secondsSinceMidnight: previousTime.hour * 3600 + minute * 60
            )
            let isBeforePreviousTime = minute < previousTime.minute
            return isBeforePreviousTime ? candidate.adding(minutes: 60) : candidate
        }

        return try TrainTime(timetableText: text)
    }

    private static func previousTime(
        of train: Train,
        before stationID: Station.ID,
        kind: StationTime.TimeKind,
        in route: Route
    ) -> TrainTime? {
        if kind == .departure, let arrival = train.stationTimes[stationID]?.arrival {
            return arrival
        }

        let orderedStationIDs = route.stationIDs(inOrderOf: train.direction)
        let index = orderedStationIDs.firstIndex(of: stationID)
        guard let index else { return nil }

        return orderedStationIDs[..<index].reversed().lazy.compactMap { previousStationID in
            let stationTime = train.stationTimes[previousStationID]
            return stationTime?.departure ?? stationTime?.arrival
        }
        .first
    }
}
