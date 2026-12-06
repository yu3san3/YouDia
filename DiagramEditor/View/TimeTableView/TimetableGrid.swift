import DiagramCore

struct TimetableGrid: Sendable {
    let stationRows: [StationRow]
    let trainColumns: [TrainColumn]
    let cellOrder: TimetableCellOrder

    var timeRows: [StationTimeReference] { cellOrder.rows }

    init(
        stations: [Station],
        trains: [Train],
        trainTypes: [TrainType],
        direction: TrainDirection
    ) {
        let orderedStations = Route.stations(stations, inOrderOf: direction)
        let cellOrder = TimetableCellOrder(
            stations: stations,
            trainIDs: trains.map(\.id),
            direction: direction
        )
        let orderedStationIDs = orderedStations.map(\.id)

        self.stationRows = Self.stationRows(
            orderedStations: orderedStations,
            direction: direction
        )
        self.cellOrder = cellOrder
        self.trainColumns = trains.map { train in
            Self.trainColumn(
                of: train,
                trainTypes: trainTypes,
                timeRows: cellOrder.rows,
                orderedStationIDs: orderedStationIDs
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

    private static func stationRows(
        orderedStations: [Station],
        direction: TrainDirection
    ) -> [StationRow] {
        orderedStations.indices.map { index in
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
    }

    private static func trainColumn(
        of train: Train,
        trainTypes: [TrainType],
        timeRows: [StationTimeReference],
        orderedStationIDs: [Station.ID]
    ) -> TrainColumn {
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
                cellText(
                    of: train,
                    at: timeRow,
                    originStationID: originStationID,
                    terminalStationID: terminalStationID,
                    orderedStationIDs: orderedStationIDs
                )
            },
            remark: train.remark
        )
    }

    private static func cellText(
        of train: Train,
        at timeRow: StationTimeReference,
        originStationID: Station.ID?,
        terminalStationID: Station.ID?,
        orderedStationIDs: [Station.ID]
    ) -> String {
        let stationTime = train.stationTimes[timeRow.stationID]
        let recordedTime = stationTime?.time(of: timeRow.kind)
        // 経由なしの駅でも、読み込んだファイルに時刻があれば表示する。
        if let recordedTime {
            return recordedTime.timetableText
        }

        let entry = StationTimeEntry(
            stationTime,
            kind: timeRow.kind
        )
        let isTimeOmitted = recordedTime == nil
        let isArrivalAtOrigin =
            timeRow.kind == .arrival && timeRow.stationID == originStationID
        let isDepartureFromTerminal =
            timeRow.kind == .departure && timeRow.stationID == terminalStationID
        let isStopWithoutTime = stationTime?.handling == .stop && isTimeOmitted
        let isOutsideRun =
            (isArrivalAtOrigin || isDepartureFromTerminal) && isStopWithoutTime
        let isNeighborStationNotGoThrough = Self.isNeighborStationNotGoThrough(
            timeRow,
            of: train,
            orderedStationIDs: orderedStationIDs
        )
        let hasStationTime = stationTime != nil
        let showsNotGoThrough =
            hasStationTime
            && isNeighborStationNotGoThrough
            && isTimeOmitted
            && !isOutsideRun
        if showsNotGoThrough {
            return Self.notGoThroughText
        }
        return Self.text(of: isOutsideRun ? .notOperated : entry)
    }

    private static func text(of entry: StationTimeEntry) -> String {
        switch entry {
        case .notOperated: "･･"
        case .notGoThrough: notGoThroughText
        case let .pass(time): time?.timetableText ?? "ﾚ"
        case let .stop(time): time?.timetableText ?? "⚪︎"
        }
    }

    private static let notGoThroughText = "||"

    /// 時刻の向きで隣にある駅 (着時刻なら 1 つ前、発時刻なら 1 つ後の駅) を、列車が経由しないか
    private static func isNeighborStationNotGoThrough(
        _ timeRow: StationTimeReference,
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
