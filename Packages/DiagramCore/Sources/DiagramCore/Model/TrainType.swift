public struct TrainType: Identifiable, Equatable, Sendable {
    public typealias ID = EntityID<TrainType>

    public let id: ID
    public var name: String
    public var shortName: String
    public var timetableTextColor: RGBColor
    public var diagramLineColor: RGBColor
    public var diagramLineStyle: LineStyle
    public var isDiagramLineBold: Bool
    public var stopMarkDrawing: StopMarkDrawing

    public init(
        id: ID = .init(),
        name: String,
        shortName: String = "",
        timetableTextColor: RGBColor = .black,
        diagramLineColor: RGBColor = .black,
        diagramLineStyle: LineStyle = .solid,
        isDiagramLineBold: Bool = false,
        stopMarkDrawing: StopMarkDrawing = .onStop
    ) {
        self.id = id
        self.name = name
        self.shortName = shortName
        self.timetableTextColor = timetableTextColor
        self.diagramLineColor = diagramLineColor
        self.diagramLineStyle = diagramLineStyle
        self.isDiagramLineBold = isDiagramLineBold
        self.stopMarkDrawing = stopMarkDrawing
    }
}

extension TrainType {
    public enum LineStyle: CaseIterable, Hashable, Sendable {
        case solid
        case dashed
        case dotted
        case dashDotted
    }

    public enum StopMarkDrawing: CaseIterable, Hashable, Sendable {
        case onStop
        case never
    }
}
