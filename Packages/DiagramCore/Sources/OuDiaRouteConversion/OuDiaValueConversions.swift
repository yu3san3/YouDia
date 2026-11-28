import DiagramCore
import OuDiaFileFormat

extension Station {
    init(_ ouDiaStation: OuDiaStation) {
        self.init(
            name: ouDiaStation.name,
            timeFormat: .init(ouDiaStation.timeFormat),
            scale: .init(ouDiaStation.scale),
            hasBoundaryLine: ouDiaStation.hasBoundaryLine,
            downTrainInfoDisplay: .init(ouDiaStation.downTrainInfoDisplay),
            upTrainInfoDisplay: .init(ouDiaStation.upTrainInfoDisplay)
        )
    }
}

extension TrainType {
    init(_ ouDiaTrainType: OuDiaTrainType) {
        self.init(
            name: ouDiaTrainType.name,
            shortName: ouDiaTrainType.shortName,
            timetableTextColor: .init(ouDiaTrainType.timetableTextColor),
            diagramLineColor: .init(ouDiaTrainType.diagramLineColor),
            diagramLineStyle: .init(ouDiaTrainType.diagramLineStyle),
            isDiagramLineBold: ouDiaTrainType.isDiagramLineBold,
            stopMarkDrawing: .init(ouDiaTrainType.stopMarkDrawing)
        )
    }
}

extension StationTime {
    init(_ ouDiaStationTime: OuDiaStationTime) {
        let handling: Handling =
            switch ouDiaStationTime.handling {
            case .stop: .stop
            case .pass: .pass
            case .notGoThrough: .notGoThrough
            }
        self.init(
            handling: handling,
            arrival: ouDiaStationTime.arrival.map(TrainTime.init),
            departure: ouDiaStationTime.departure.map(TrainTime.init)
        )
    }
}

extension OuDiaStationTime {
    init(_ stationTime: StationTime) {
        let handling: Handling =
            switch stationTime.handling {
            case .stop: .stop
            case .pass: .pass
            case .notGoThrough: .notGoThrough
            }
        self.init(
            handling: handling,
            arrival: stationTime.arrival.map(OuDiaTime.init),
            departure: stationTime.departure.map(OuDiaTime.init)
        )
    }
}

extension TrainTime {
    init(_ ouDiaTime: OuDiaTime) {
        self.init(
            secondsSinceMidnight: ouDiaTime.hour * 3600 + ouDiaTime.minute * 60 + ouDiaTime.second
        )
    }
}

extension OuDiaTime {
    /// `TrainTime` は 0:00:00 から 23:59:59 までに収まるため、変換に失敗しない。
    init(_ trainTime: TrainTime) {
        self = OuDiaTime(
            hour: trainTime.hour,
            minute: trainTime.minute,
            second: trainTime.second
        )!
    }
}

extension DefaultStationSpacing {
    init(ouDiaValue: Int) {
        self.init(minutes: ouDiaValue / 60)
    }

    var ouDiaValue: Int {
        minutes * 60
    }
}

extension RGBColor {
    init(_ ouDiaColor: OuDiaColor) {
        self.init(
            red: ouDiaColor.red,
            green: ouDiaColor.green,
            blue: ouDiaColor.blue
        )
    }
}

extension OuDiaColor {
    init(_ color: RGBColor) {
        self.init(
            red: color.red,
            green: color.green,
            blue: color.blue
        )
    }
}

extension Station.TimeFormat {
    init(_ format: OuDiaStation.TimeFormat) {
        self =
            switch format {
            case .departure: .departure
            case .arrivalAndDeparture: .arrivalAndDeparture
            case .arrivalForDown: .arrivalForDown
            case .arrivalForUp: .arrivalForUp
            }
    }
}

extension OuDiaStation.TimeFormat {
    init(_ format: Station.TimeFormat) {
        self =
            switch format {
            case .departure: .departure
            case .arrivalAndDeparture: .arrivalAndDeparture
            case .arrivalForDown: .arrivalForDown
            case .arrivalForUp: .arrivalForUp
            }
    }
}

extension Station.Scale {
    init(_ scale: OuDiaStation.Scale) {
        self =
            switch scale {
            case .normal: .normal
            case .major: .major
            }
    }
}

extension OuDiaStation.Scale {
    init(_ scale: Station.Scale) {
        self =
            switch scale {
            case .normal: .normal
            case .major: .major
            }
    }
}

extension Station.TrainInfoDisplay {
    init(_ display: OuDiaStation.TrainInfoDisplay) {
        self =
            switch display {
            case .anytime: .anytime
            case .never: .never
            }
    }
}

extension OuDiaStation.TrainInfoDisplay {
    init(_ display: Station.TrainInfoDisplay) {
        self =
            switch display {
            case .anytime: .anytime
            case .never: .never
            }
    }
}

extension TrainType.LineStyle {
    init(_ style: OuDiaTrainType.LineStyle) {
        self =
            switch style {
            case .solid: .solid
            case .dashed: .dashed
            case .dotted: .dotted
            case .dashDotted: .dashDotted
            }
    }
}

extension OuDiaTrainType.LineStyle {
    init(_ style: TrainType.LineStyle) {
        self =
            switch style {
            case .solid: .solid
            case .dashed: .dashed
            case .dotted: .dotted
            case .dashDotted: .dashDotted
            }
    }
}

extension TrainType.StopMarkDrawing {
    init(_ drawing: OuDiaTrainType.StopMarkDrawing) {
        self =
            switch drawing {
            case .onStop: .onStop
            case .never: .never
            }
    }
}

extension OuDiaTrainType.StopMarkDrawing {
    init(_ drawing: TrainType.StopMarkDrawing) {
        self =
            switch drawing {
            case .onStop: .onStop
            case .never: .never
            }
    }
}
