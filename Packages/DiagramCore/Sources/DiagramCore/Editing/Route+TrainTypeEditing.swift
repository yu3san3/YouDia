import Foundation

extension Route {
    public mutating func appendTrainType(_ trainType: TrainType) {
        trainTypes.append(trainType)
    }

    @discardableResult
    public mutating func duplicateTrainType(_ trainTypeID: TrainType.ID) throws -> TrainType.ID {
        let index = trainTypes.firstIndex(where: { $0.id == trainTypeID })
        guard let index else { throw RouteEditingError.trainTypeNotFound }

        let original = trainTypes[index]
        let duplicate = TrainType(
            name: original.name,
            shortName: original.shortName,
            timetableTextColor: original.timetableTextColor,
            diagramLineColor: original.diagramLineColor,
            diagramLineStyle: original.diagramLineStyle,
            isDiagramLineBold: original.isDiagramLineBold,
            stopMarkDrawing: original.stopMarkDrawing
        )
        trainTypes.insert(duplicate, at: index + 1)
        return duplicate.id
    }

    /// 列車が使っている種別と、最後の 1 つの種別は削除できない。
    public mutating func removeTrainType(_ trainTypeID: TrainType.ID) throws {
        let isInUse = timetables.flatMap(\.allTrains).contains { $0.trainTypeID == trainTypeID }
        guard !isInUse else { throw RouteEditingError.trainTypeInUse }

        guard trainTypes.count > 1 else { throw RouteEditingError.lastTrainType }

        trainTypes.removeAll { $0.id == trainTypeID }
    }

    /// 端を越える場合は何もしない。
    public mutating func moveTrainTypes(
        _ trainTypeIDs: Set<TrainType.ID>,
        by offset: Int
    ) {
        let indices = IndexSet(
            trainTypes.indices.filter { trainTypeIDs.contains(trainTypes[$0].id) }
        )
        trainTypes.move(at: indices, by: offset)
    }
}
