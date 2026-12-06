import DiagramCore

@testable import DiagramEditor

extension Route {
    var firstDownTimetableCellOrder: TimetableCellOrder {
        .init(
            stations: stations,
            trainIDs: timetables[0].downTrains.map(\.id),
            direction: .down
        )
    }

    func cellInFirstDownTimetable(
        trainIndex: Int,
        stationIndex: Int,
        kind: StationTime.TimeKind
    ) -> TimetableCell {
        .init(
            trainID: timetables[0].downTrains[trainIndex].id,
            stationID: stations[stationIndex].id,
            kind: kind
        )
    }
}
