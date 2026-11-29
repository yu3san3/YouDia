import DiagramCore

struct TimetableGrid: Sendable {
    let stationRows: [StationRow]
    let timeRows: [TimeRow]
    let trainColumns: [TrainColumn]

    init(
        stations: [Station],
        trains: [Train],
        trainTypes: [TrainType],
        direction: TrainDirection
    ) {
        let orderedStations = Route.stations(stations, inOrderOf: direction)
        let stationRows = orderedStations.indices.map { index in
            let station = orderedStations[index]
            let nextIndex = index + 1
            let nextStation =
                orderedStations.indices.contains(nextIndex) ? orderedStations[nextIndex] : nil
            let stationWithBoundaryLine = direction == .down ? station : nextStation
            let hasBoundaryLineBelow =
                nextStation != nil && stationWithBoundaryLine?.hasBoundaryLine == true
            return StationRow(
                stationID: station.id,
                name: station.name,
                timeKinds: station.timeFormat.timeKinds(for: direction),
                hasBoundaryLineBelow: hasBoundaryLineBelow
            )
        }
        let timeRows = stationRows.flatMap { stationRow in
            stationRow.timeKinds.map { TimeRow(stationID: stationRow.stationID, kind: $0) }
        }

        let orderedStationIDs = orderedStations.map(\.id)

        self.stationRows = stationRows
        self.timeRows = timeRows
        self.trainColumns = trains.map { train in
            let trainType = trainTypes.first { $0.id == train.trainTypeID }
            let originStationID = train.originStationID(in: orderedStationIDs)
            let terminalStationID = train.terminalStationID(in: orderedStationIDs)
            return .init(
                trainID: train.id,
                number: train.number,
                typeShortName: trainType?.shortName.isEmpty == false
                    ? trainType?.shortName ?? "" : trainType?.name ?? "",
                textColor: trainType?.timetableTextColor ?? .black,
                name: [train.name, train.suffixNumber.isEmpty ? "" : "\(train.suffixNumber)号"]
                    .filter { !$0.isEmpty }
                    .joined(separator: " "),
                times: timeRows.map { timeRow in
                    let stationTime = train.stationTimes[timeRow.stationID]
                    let isTimeOmitted = stationTime?.time(of: timeRow.kind) == nil
                    let isArrivalAtOrigin =
                        timeRow.kind == .arrival && timeRow.stationID == originStationID
                    let isDepartureFromTerminal =
                        timeRow.kind == .departure && timeRow.stationID == terminalStationID
                    let isStopWithoutTime = stationTime?.handling == .stop && isTimeOmitted
                    let isOutsideRun =
                        (isArrivalAtOrigin || isDepartureFromTerminal) && isStopWithoutTime
                    let facesNotGoThrough = Self.facesNotGoThrough(
                        timeRow,
                        of: train,
                        orderedStationIDs: orderedStationIDs
                    )
                    let hasStationTime = stationTime != nil
                    let showsNotGoThrough =
                        hasStationTime
                        && facesNotGoThrough
                        && isTimeOmitted
                        && !isOutsideRun
                    if showsNotGoThrough {
                        return Self.notGoThroughText
                    }
                    return Self.text(
                        of: isOutsideRun ? nil : stationTime,
                        kind: timeRow.kind
                    )
                },
                remark: train.remark
            )
        }
    }

    static func make(_ input: Input) async -> TimetableGrid {
        .init(
            stations: input.stations,
            trains: input.trains,
            trainTypes: input.trainTypes,
            direction: input.direction
        )
    }

    func cell(
        movedFrom cell: TimetableCell,
        by move: CellMove
    ) -> TimetableCell? {
        let columnIndex = trainColumns.firstIndex { $0.trainID == cell.trainID }
        let rowIndex = timeRows.firstIndex(of: .init(stationID: cell.stationID, kind: cell.kind))
        guard
            let columnIndex,
            let rowIndex
        else { return nil }

        let (newColumnIndex, newRowIndex) =
            switch move {
            case .up: (columnIndex, rowIndex - 1)
            case .down: (columnIndex, rowIndex + 1)
            case .left: (columnIndex - 1, rowIndex)
            case .right: (columnIndex + 1, rowIndex)
            }
        let isColumnInRange = trainColumns.indices.contains(newColumnIndex)
        let isRowInRange = timeRows.indices.contains(newRowIndex)
        guard
            isColumnInRange,
            isRowInRange
        else { return nil }

        let timeRow = timeRows[newRowIndex]
        return .init(
            trainID: trainColumns[newColumnIndex].trainID,
            stationID: timeRow.stationID,
            kind: timeRow.kind
        )
    }

    static func text(
        of stationTime: StationTime?,
        kind: StationTime.TimeKind
    ) -> String {
        guard let stationTime else { return "･･" }

        let time = stationTime.time(of: kind)
        if let time {
            return time.timetableText
        }
        switch stationTime.handling {
        case .stop: return "⚪︎"
        case .pass: return "ﾚ"
        case .notGoThrough: return notGoThroughText
        }
    }

    private static let notGoThroughText = "||"

    private static func facesNotGoThrough(
        _ timeRow: TimeRow,
        of train: Train,
        orderedStationIDs: [Station.ID]
    ) -> Bool {
        let stationIndex = orderedStationIDs.firstIndex(of: timeRow.stationID)
        guard let stationIndex else { return false }

        let neighborIndex =
            switch timeRow.kind {
            case .arrival: stationIndex - 1
            case .departure: stationIndex + 1
            }
        guard orderedStationIDs.indices.contains(neighborIndex) else { return false }

        let neighborStationID = orderedStationIDs[neighborIndex]
        return train.stationTimes[neighborStationID]?.handling == .notGoThrough
    }
}

extension TimetableGrid {
    struct Input: Equatable, Sendable {
        let stations: [Station]
        let trains: [Train]
        let trainTypes: [TrainType]
        let direction: TrainDirection
    }

    struct StationRow: Sendable {
        let stationID: Station.ID
        let name: String
        let timeKinds: [StationTime.TimeKind]
        let hasBoundaryLineBelow: Bool
    }

    enum CellMove {
        case up
        case down
        case left
        case right
    }

    struct TimeRow: Hashable, Sendable {
        let stationID: Station.ID
        let kind: StationTime.TimeKind
    }

    struct TrainColumn: Sendable {
        let trainID: Train.ID
        let number: String
        let typeShortName: String
        let textColor: RGBColor
        let name: String
        let times: [String]
        let remark: String
    }
}

extension StationTime.TimeKind {
    var label: String {
        switch self {
        case .arrival: String(localized: "Arr")
        case .departure: String(localized: "Dep")
        }
    }
}
