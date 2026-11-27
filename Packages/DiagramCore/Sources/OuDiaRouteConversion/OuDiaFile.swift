import DiagramCore
import Foundation
import OuDiaFileFormat

public struct OuDiaFile: Sendable {
    private let document: OuDiaDocument
    private let sourceBlocks: SourceBlocks

    public static func read(_ data: Data) throws -> (route: Route, file: OuDiaFile) {
        let document = try OuDiaDocument(data: data)
        return read(document)
    }

    public static func makeNew() -> (route: Route, file: OuDiaFile) {
        do {
            let document = try OuDiaDocument(text: OuDiaTemplate.newFileText)
            return read(document)
        } catch {
            preconditionFailure("The template of a new file is invalid: \(error)")
        }
    }

    public func data(writing route: Route) throws -> Data {
        var document = document
        document.route = try OuDiaRouteWriter(
            sourceRoute: self.document.route,
            sourceBlocks: sourceBlocks
        )
        .ouDiaRoute(writing: route)
        return try document.data()
    }

    private static func read(_ document: OuDiaDocument) -> (route: Route, file: OuDiaFile) {
        var reader = OuDiaRouteReader()
        let route = reader.route(reading: document.route)
        let file = OuDiaFile(
            document: document,
            sourceBlocks: reader.sourceBlocks
        )
        return (route, file)
    }
}

public enum OuDiaFileWritingError: Error {
    case unknownTrainType
}

struct SourceBlocks: Sendable {
    var stations: [Station.ID: OuDiaStation] = [:]
    var trainTypes: [TrainType.ID: OuDiaTrainType] = [:]
    var timetables: [Timetable.ID: OuDiaTimetable] = [:]
    var trains: [Train.ID: OuDiaTrain] = [:]
}
