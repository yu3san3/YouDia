import CoreGraphics
import DiagramCore

extension DiagramGeometry {
    struct TrainPath: Sendable {
        let id: Train.ID
        let direction: TrainDirection
        /// `DiagramGeometry.lineStyles` の番号
        let typeIndex: Int
        /// 列車番号・列車名・号数をつなげた文字列
        let label: String
        let visits: [Visit]
        /// 0 時をまたぐ箇所で分けた折れ線
        let polylines: [Polyline]
        /// 停車時間が 1 分未満の途中駅の位置
        let stopMarks: [CGPoint]

        init(
            train: Train,
            orderedStations: [Station],
            distanceByStationID: [Station.ID: CGFloat],
            typeIndex: Int
        ) {
            let junctionFirstRowIDBySecondRowID = Self.junctionFirstRowIDBySecondRowID(
                of: train,
                orderedStations: orderedStations
            )
            let visitGroups = Self.continuousVisitGroups(
                of: train,
                orderedStations: orderedStations,
                distanceByStationID: distanceByStationID,
                junctionFirstRowIDBySecondRowID: junctionFirstRowIDBySecondRowID
            )
            let junctionRowPairs = Self.junctionRowPairs(
                in: visitGroups,
                junctionFirstRowIDBySecondRowID: junctionFirstRowIDBySecondRowID
            )
            let tripNumber = train.suffixNumber.isEmpty ? "" : "\(train.suffixNumber)号"
            let pointGroups = Self.pointGroups(
                of: visitGroups,
                joiningAt: junctionRowPairs
            )

            id = train.id
            direction = train.direction
            self.typeIndex = typeIndex
            label = [train.number, train.name, tripNumber]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            visits = visitGroups.flatMap(\.self)
            polylines = pointGroups.flatMap(Self.splitAtMidnight)
            stopMarks =
                Self.middleStopMarks(in: visitGroups) + junctionRowPairs.flatMap(\.stopMarks)
        }

        static func splitAtMidnight(_ points: [CGPoint]) -> [Polyline] {
            guard var previousPoint = points.first else { return [] }

            var polylines: [Polyline] = []
            var currentPoints = [previousPoint]
            for point in points.dropFirst() {
                if point.x < previousPoint.x {
                    currentPoints.append(.init(x: point.x + minutesPerDay, y: point.y))
                    polylines.append(.init(points: currentPoints))
                    currentPoints = [.init(x: previousPoint.x - minutesPerDay, y: previousPoint.y)]
                }
                currentPoints.append(point)
                previousPoint = point
            }
            polylines.append(.init(points: currentPoints))

            return polylines.filter { $0.points.count >= 2 }
        }

        private static func pointGroups(
            of visitGroups: [[Visit]],
            joiningAt junctionRowPairs: [JunctionRowPair]
        ) -> [[CGPoint]] {
            var pointGroups = visitGroups.map { visitGroup in
                visitGroup.flatMap { visit in
                    visit.minutes.map { CGPoint(x: $0, y: visit.distance) }
                }
            }
            for junctionRowPair in junctionRowPairs {
                let firstIndex = junctionRowPair.firstGroupIndex
                if let firstRowDwellEnd = junctionRowPair.firstRowDwellEnd {
                    pointGroups[firstIndex].append(firstRowDwellEnd)
                }
                if let secondRowDwellStart = junctionRowPair.secondRowDwellStart {
                    pointGroups[firstIndex + 1].insert(
                        secondRowDwellStart,
                        at: 0
                    )
                }
            }
            return pointGroups
        }

        private static func middleStopMarks(in visitGroups: [[Visit]]) -> [CGPoint] {
            visitGroups.flatMap { visitGroup in
                visitGroup
                    .dropFirst()
                    .dropLast()
                    .filter {
                        $0.isStop
                            && !$0.isTimeEstimated
                            && Set($0.minutes).count == 1
                    }
                    .compactMap { visit in
                        visit.minutes.first.map { CGPoint(x: $0, y: visit.distance) }
                    }
            }
        }

        private static func junctionFirstRowIDBySecondRowID(
            of train: Train,
            orderedStations: [Station]
        ) -> [Station.ID: Station.ID] {
            var firstRowIDBySecondRowID: [Station.ID: Station.ID] = [:]
            var previousStation: Station?
            var isAfterNotGoThrough = false
            for station in orderedStations {
                guard let stationTime = train.stationTimes[station.id] else {
                    previousStation = nil
                    isAfterNotGoThrough = false
                    continue
                }
                if stationTime.handling == .notGoThrough {
                    isAfterNotGoThrough = true
                    continue
                }

                let isSameStationName = previousStation?.name == station.name
                if isAfterNotGoThrough, isSameStationName, let previousStation {
                    firstRowIDBySecondRowID[station.id] = previousStation.id
                }
                previousStation = station
                isAfterNotGoThrough = false
            }
            return firstRowIDBySecondRowID
        }

        private static func junctionRowPairs(
            in visitGroups: [[Visit]],
            junctionFirstRowIDBySecondRowID: [Station.ID: Station.ID]
        ) -> [JunctionRowPair] {
            visitGroups.indices.dropLast().compactMap { index in
                let firstRow = visitGroups[index].last
                let secondRow = visitGroups[index + 1].first
                let firstRowIDOfSecondRow = secondRow.flatMap {
                    junctionFirstRowIDBySecondRowID[$0.stationID]
                }
                let isSameJunction = firstRowIDOfSecondRow == firstRow?.stationID
                guard
                    let firstRow,
                    let secondRow,
                    isSameJunction
                else { return nil }

                return JunctionRowPair(
                    firstGroupIndex: index,
                    firstRow: firstRow,
                    secondRow: secondRow
                )
            }
        }

        private static func continuousVisitGroups(
            of train: Train,
            orderedStations: [Station],
            distanceByStationID: [Station.ID: CGFloat],
            junctionFirstRowIDBySecondRowID: [Station.ID: Station.ID]
        ) -> [[Visit]] {
            let estimatedMinutes = estimatedMinutesOfTimelessStations(
                of: train,
                orderedStations: orderedStations,
                distanceByStationID: distanceByStationID,
                junctionFirstRowIDBySecondRowID: junctionFirstRowIDBySecondRowID
            )
            var visitGroups: [[Visit]] = [[]]
            for station in orderedStations {
                guard
                    let stationTime = train.stationTimes[station.id],
                    stationTime.handling != .notGoThrough
                else {
                    visitGroups.append([])
                    continue
                }

                let visit = distanceByStationID[station.id].flatMap { distance in
                    Visit(
                        stationID: station.id,
                        distance: distance,
                        stationTime: stationTime,
                        estimatedMinute: estimatedMinutes[station.id],
                        kindsInTimetable: station.timeFormat.timeKinds(for: train.direction)
                    )
                }
                guard let visit else { continue }

                visitGroups[visitGroups.count - 1].append(visit)
            }
            return visitGroups.filter { !$0.isEmpty }
        }

        private static func estimatedMinutesOfTimelessStations(
            of train: Train,
            orderedStations: [Station],
            distanceByStationID: [Station.ID: CGFloat],
            junctionFirstRowIDBySecondRowID: [Station.ID: Station.ID]
        ) -> [Station.ID: CGFloat] {
            var estimatedMinutes: [Station.ID: CGFloat] = [:]
            var previousTimedStation: (minute: CGFloat, traveledDistance: CGFloat)?
            var timelessStations: [(id: Station.ID, traveledDistance: CGFloat)] = []
            var traveledDistance: CGFloat = 0
            var previousDistance: CGFloat?
            for station in orderedStations {
                guard let stationTime = train.stationTimes[station.id] else {
                    previousTimedStation = nil
                    timelessStations = []
                    previousDistance = nil
                    continue
                }
                let isNotGoThrough = stationTime.handling == .notGoThrough
                guard
                    !isNotGoThrough,
                    let distance = distanceByStationID[station.id]
                else { continue }

                let isJunctionSecondRow = junctionFirstRowIDBySecondRowID[station.id] != nil
                if let previousDistance, !isJunctionSecondRow {
                    traveledDistance += abs(distance - previousDistance)
                }
                previousDistance = distance

                let minutes = [stationTime.arrival, stationTime.departure]
                    .compactMap { $0 }
                    .map { DiagramGeometry.minute(of: $0) }
                guard
                    let firstMinute = minutes.first,
                    let lastMinute = minutes.last
                else {
                    timelessStations.append((station.id, traveledDistance))
                    continue
                }

                if let previousTimedStation {
                    let interpolatedMinutes = interpolatedMinutes(
                        of: timelessStations,
                        from: previousTimedStation,
                        to: (firstMinute, traveledDistance)
                    )
                    estimatedMinutes.merge(interpolatedMinutes) { _, new in new }
                }
                timelessStations = []
                previousTimedStation = (lastMinute, traveledDistance)
            }
            return estimatedMinutes
        }

        private static func interpolatedMinutes(
            of timelessStations: [(id: Station.ID, traveledDistance: CGFloat)],
            from start: (minute: CGFloat, traveledDistance: CGFloat),
            to end: (minute: CGFloat, traveledDistance: CGFloat)
        ) -> [Station.ID: CGFloat] {
            let crossesMidnight = end.minute < start.minute
            let endMinute = crossesMidnight ? end.minute + minutesPerDay : end.minute
            let length = end.traveledDistance - start.traveledDistance
            var minutes: [Station.ID: CGFloat] = [:]
            for timelessStation in timelessStations {
                let progress = timelessStation.traveledDistance - start.traveledDistance
                let ratio = length > 0 ? progress / length : 0
                let minute = start.minute + (endMinute - start.minute) * ratio
                minutes[timelessStation.id] = minute.truncatingRemainder(
                    dividingBy: minutesPerDay
                )
            }
            return minutes
        }

        /// 経由なしの区間を挟んで並ぶ、同じ分岐駅の 2 つの行。
        ///
        /// 列車が先に通る行を先の行、後に通る行を後の行と呼ぶ。上り列車では、ダイヤグラムで下にある行が先の行になる。
        private struct JunctionRowPair: Sendable {
            let firstGroupIndex: Int
            let firstRowDwellEnd: CGPoint?
            let secondRowDwellStart: CGPoint?
            let stopMarks: [CGPoint]

            init(
                firstGroupIndex: Int,
                firstRow: Visit,
                secondRow: Visit
            ) {
                let departure = secondRow.times.first { $0.kind == .departure }
                let departureMinute = departure?.minute
                let departsAfterFirstRowEnd = departureMinute != firstRow.minutes.last
                let arrival = firstRow.times.first { $0.kind == .arrival }
                let arrivalMinute = arrival?.minute
                let arrivesBeforeSecondRowStart = arrivalMinute != secondRow.minutes.first
                let isStopOnBothRows = firstRow.isStop && secondRow.isStop
                let isTimeRecordedOnBothRows =
                    !firstRow.isTimeEstimated && !secondRow.isTimeEstimated
                let hasNoDwellTime = Set(firstRow.minutes + secondRow.minutes).count == 1
                let hasStopMark =
                    isStopOnBothRows
                    && isTimeRecordedOnBothRows
                    && hasNoDwellTime

                let departurePointOnFirstRow = departureMinute.map {
                    CGPoint(x: $0, y: firstRow.distance)
                }
                let arrivalPointOnSecondRow = arrivalMinute.map {
                    CGPoint(x: $0, y: secondRow.distance)
                }
                let rowPoints = [firstRow, secondRow].compactMap { visit in
                    visit.minutes.first.map { CGPoint(x: $0, y: visit.distance) }
                }

                self.firstGroupIndex = firstGroupIndex
                firstRowDwellEnd = departsAfterFirstRowEnd ? departurePointOnFirstRow : nil
                secondRowDwellStart = arrivesBeforeSecondRowStart ? arrivalPointOnSecondRow : nil
                stopMarks = hasStopMark ? rowPoints : []
            }
        }
    }

    struct Visit: Sendable {
        let stationID: Station.ID
        let distance: CGFloat
        let isStop: Bool
        let isTimeEstimated: Bool
        let times: [Time]

        var minutes: [CGFloat] { times.map(\.minute) }

        /// ダイヤグラム上で選べる時刻
        var selectableTimes: [Time] { times.filter(\.isSelectable) }

        init?(
            stationID: Station.ID,
            distance: CGFloat,
            stationTime: StationTime,
            estimatedMinute: CGFloat?,
            kindsInTimetable: [StationTime.TimeKind]
        ) {
            let recordedTimes = [StationTime.TimeKind.arrival, .departure].compactMap { kind in
                stationTime.time(of: kind).map { time in
                    Time(
                        kind: kind,
                        minute: DiagramGeometry.minute(of: time),
                        isSelectable: kindsInTimetable.contains(kind)
                    )
                }
            }
            let estimatedTimes = estimatedMinute.map { minute in
                [
                    Time(
                        kind: .departure,
                        minute: minute,
                        isSelectable: false
                    )
                ]
            }
            let times = recordedTimes.isEmpty ? estimatedTimes ?? [] : recordedTimes
            guard !times.isEmpty else { return nil }

            self.stationID = stationID
            self.distance = distance
            self.isStop = stationTime.handling == .stop
            self.isTimeEstimated = recordedTimes.isEmpty
            self.times = times
        }

        struct Time: Sendable {
            let kind: StationTime.TimeKind
            let minute: CGFloat
            /// false の時刻は、線を引くのにだけ使う。
            let isSelectable: Bool
        }
    }

    struct Polyline: Sendable {
        let points: [CGPoint]
        let bounds: CGRect

        init(points: [CGPoint]) {
            let xs = points.map(\.x)
            let ys = points.map(\.y)
            let minPoint = CGPoint(x: xs.min() ?? 0, y: ys.min() ?? 0)
            let maxPoint = CGPoint(x: xs.max() ?? 0, y: ys.max() ?? 0)

            self.points = points
            self.bounds = .init(
                x: minPoint.x,
                y: minPoint.y,
                width: maxPoint.x - minPoint.x,
                height: maxPoint.y - minPoint.y
            )
        }
    }
}
