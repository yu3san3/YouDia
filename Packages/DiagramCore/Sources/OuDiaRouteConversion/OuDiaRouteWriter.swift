import DiagramCore
import OuDiaFileFormat

struct OuDiaRouteWriter {
    let sourceRoute: OuDiaRoute
    let sourceBlocks: SourceBlocks

    func ouDiaRoute(writing route: Route) throws(OuDiaFileWritingError) -> OuDiaRoute {
        var timetables: [OuDiaTimetable] = []
        for timetable in route.timetables {
            timetables.append(
                try ouDiaTimetable(
                    writing: timetable,
                    route: route
                )
            )
        }

        var ouDiaRoute = sourceRoute
        ouDiaRoute.name = route.name
        ouDiaRoute.stations = route.stations.map(ouDiaStation)
        ouDiaRoute.trainTypes = route.trainTypes.map(ouDiaTrainType)
        ouDiaRoute.timetables = timetables
        ouDiaRoute.diagramStartTime = .init(route.diagramStartTime)
        let loadedSpacing = DefaultStationSpacing(
            ouDiaValue: sourceRoute.defaultDiagramStationSpacing
        )
        if route.defaultStationSpacing != loadedSpacing {
            ouDiaRoute.defaultDiagramStationSpacing = route.defaultStationSpacing.ouDiaValue
        }
        ouDiaRoute.comment = route.comment
        return ouDiaRoute
    }

    private func ouDiaStation(writing station: Station) -> OuDiaStation {
        var ouDiaStation = sourceBlocks.stations[station.id] ?? .init(name: station.name)
        ouDiaStation.name = station.name
        ouDiaStation.timeFormat = .init(station.timeFormat)
        ouDiaStation.scale = .init(station.scale)
        ouDiaStation.hasBoundaryLine = station.hasBoundaryLine
        ouDiaStation.downTrainInfoDisplay = .init(station.downTrainInfoDisplay)
        ouDiaStation.upTrainInfoDisplay = .init(station.upTrainInfoDisplay)
        return ouDiaStation
    }

    private func ouDiaTrainType(writing trainType: TrainType) -> OuDiaTrainType {
        var ouDiaTrainType = sourceBlocks.trainTypes[trainType.id] ?? .init(name: trainType.name)
        ouDiaTrainType.name = trainType.name
        ouDiaTrainType.shortName = trainType.shortName
        ouDiaTrainType.timetableTextColor = .init(trainType.timetableTextColor)
        ouDiaTrainType.diagramLineColor = .init(trainType.diagramLineColor)
        ouDiaTrainType.diagramLineStyle = .init(trainType.diagramLineStyle)
        ouDiaTrainType.isDiagramLineBold = trainType.isDiagramLineBold
        ouDiaTrainType.stopMarkDrawing = .init(trainType.stopMarkDrawing)
        return ouDiaTrainType
    }

    private func ouDiaTimetable(
        writing timetable: Timetable,
        route: Route
    ) throws(OuDiaFileWritingError) -> OuDiaTimetable {
        var ouDiaTimetable = sourceBlocks.timetables[timetable.id] ?? .init(name: timetable.name)
        ouDiaTimetable.name = timetable.name
        ouDiaTimetable.downTrains = try ouDiaTrains(
            writing: timetable.downTrains,
            route: route
        )
        ouDiaTimetable.upTrains = try ouDiaTrains(
            writing: timetable.upTrains,
            route: route
        )
        return ouDiaTimetable
    }

    private func ouDiaTrains(
        writing trains: [Train],
        route: Route
    ) throws(OuDiaFileWritingError) -> [OuDiaTrain] {
        var ouDiaTrains: [OuDiaTrain] = []
        for train in trains {
            let typeIndex = route.trainTypes.firstIndex { $0.id == train.trainTypeID }
            guard let typeIndex else { throw .unknownTrainType }

            var ouDiaTrain = sourceBlocks.trains[train.id] ?? .init(trainTypeIndex: typeIndex)
            ouDiaTrain.trainTypeIndex = typeIndex
            ouDiaTrain.number = train.number
            ouDiaTrain.name = train.name
            ouDiaTrain.suffixNumber = train.suffixNumber
            ouDiaTrain.remark = train.remark
            ouDiaTrain.stationTimes = route.stations(inOrderOf: train.direction).map { station in
                train.stationTimes[station.id].map(OuDiaStationTime.init)
            }
            ouDiaTrains.append(ouDiaTrain)
        }
        return ouDiaTrains
    }
}
