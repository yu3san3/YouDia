public enum RouteEditingError: Error, Equatable {
    case timetableNotFound
    case trainNotFound
    case stationNotFound
    case trainTypeNotFound
    case trainTypeInUse
    case lastTrainType
    case lastTimetable
    case invalidTimeInput(String)
    case cannotJoinTrain
    case cannotSplitTrain
}
