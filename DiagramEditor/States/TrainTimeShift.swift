import DiagramCore

struct TrainTimeShift: Equatable {
    let trainIDs: Set<Train.ID>
    let scope: TimeShiftScope
    var minutes = 0

    func applied(
        to route: Route,
        in timetableID: Timetable.ID
    ) throws -> Route {
        var shiftedRoute = route
        for trainID in trainIDs {
            try shiftedRoute.shiftTimes(
                ofTrain: trainID,
                in: timetableID,
                by: minutes,
                scope: scope
            )
        }
        return shiftedRoute
    }
}
