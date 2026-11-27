extension Route {
    @discardableResult
    public mutating func appendTimetable(named name: String) -> Timetable.ID {
        let timetable = Timetable(name: name)
        timetables.append(timetable)
        return timetable.id
    }

    /// 列車も複製する。
    @discardableResult
    public mutating func duplicateTimetable(
        _ timetableID: Timetable.ID,
        named name: String
    ) throws -> Timetable.ID {
        let index = timetables.firstIndex(where: { $0.id == timetableID })
        guard let index else { throw RouteEditingError.timetableNotFound }

        let original = timetables[index]
        let duplicate = Timetable(
            name: name,
            downTrains: original.downTrains.map { $0.duplicated() },
            upTrains: original.upTrains.map { $0.duplicated() }
        )
        timetables.insert(duplicate, at: index + 1)
        return duplicate.id
    }

    /// 最後の 1 つのダイヤは削除できない。
    public mutating func removeTimetable(_ timetableID: Timetable.ID) throws {
        guard timetables.count > 1 else { throw RouteEditingError.lastTimetable }

        timetables.removeAll { $0.id == timetableID }
    }

    public mutating func renameTimetable(
        _ timetableID: Timetable.ID,
        to name: String
    ) throws {
        try updateTimetable(timetableID) { $0.name = name }
    }
}
