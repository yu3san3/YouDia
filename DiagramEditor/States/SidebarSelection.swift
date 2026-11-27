import DiagramCore

enum SidebarSelection: Hashable {
    case routeInfo
    case stations
    case trainTypes
    case timetable(Timetable.ID)
}
