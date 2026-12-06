import DiagramCore
import SwiftUI

@MainActor
struct PrintingActions {
    let route: Route
    let timetableID: Timetable.ID
    let direction: TrainDirection
    let diagramViewState: DiagramViewState
    let environment: EnvironmentValues

    func printTimetable() {
        let grid = TimetableGrid(
            stations: route.stations,
            trains: route.timetable(with: timetableID)?.trains(for: direction) ?? [],
            trainTypes: route.trainTypes,
            direction: direction
        )
        runPrintOperation(for: TimetableCanvasContent(grid: grid))
    }

    func printDiagram() {
        let geometry = DiagramGeometry(
            stations: route.stations,
            trains: route.timetable(with: timetableID)?.allTrains ?? [],
            trainTypes: route.trainTypes,
            spacing: StationSpacing(route: route)
        )
        let content = DiagramCanvasContent(
            geometry: geometry,
            scale: diagramViewState.scale,
            shownDirections: diagramViewState.shownDirections,
            emphasizedTrainIDs: [],
            trainLabelVisibility: diagramViewState.trainLabelVisibility
        )
        runPrintOperation(for: content)
    }

    private func runPrintOperation(for content: some FrozenHeaderCanvasContent) {
        #if os(macOS)
            let printView = FrozenHeaderPrintView(
                content: content,
                environment: environment
            )
            let printInfo = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo()
            printInfo.orientation = .landscape
            printInfo.horizontalPagination = .automatic
            printInfo.verticalPagination = .automatic
            let operation = NSPrintOperation(view: printView, printInfo: printInfo)
            operation.jobTitle = route.name
            operation.run()
        #endif
    }
}

extension FocusedValues {
    @Entry var printingActions: PrintingActions?
}
