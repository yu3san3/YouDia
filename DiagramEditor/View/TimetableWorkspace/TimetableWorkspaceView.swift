import DiagramCore
import SwiftUI

struct TimetableWorkspaceView: View {
    private enum Const {
        static let minPaneWidth: CGFloat = 200
        static let minPaneHeight: CGFloat = 120
    }

    let route: Route
    let timetableID: Timetable.ID
    let layout: EditorLayout
    let direction: TrainDirection
    let diagramViewState: DiagramViewState
    let selection: EditorSelection
    let actions: TimetableEditingActions?
    var onOpenTrain: (() -> Void)?
    var onOpenTrainProperties: (() -> Void)?

    var body: some View {
        let timetable = TimetablePane(
            route: route,
            timetableID: timetableID,
            direction: direction,
            selection: selection,
            actions: actions,
            onOpenTrainProperties: onOpenTrainProperties
        )
        let diagram = DiagramPane(
            route: route,
            timetableID: timetableID,
            diagramViewState: diagramViewState,
            selection: selection,
            onOpenTrain: onOpenTrain
        )

        switch layout {
        case .timetable:
            timetable
        case .diagram:
            diagram
        case .splitVertically:
            #if os(macOS)
                VSplitView {
                    timetable

                    diagram
                }
            #else
                VStack(spacing: 0) {
                    timetable

                    Divider()

                    diagram
                }
            #endif
        case .splitHorizontally:
            #if os(macOS)
                HSplitView {
                    timetable

                    diagram
                }
            #else
                HStack(spacing: 0) {
                    timetable

                    Divider()

                    diagram
                }
            #endif
        }
    }

    private struct TimetablePane: View {
        let route: Route
        let timetableID: Timetable.ID
        let direction: TrainDirection
        let selection: EditorSelection
        let actions: TimetableEditingActions?
        var onOpenTrainProperties: (() -> Void)?

        var body: some View {
            TimeTableView(
                route: route,
                timetableID: timetableID,
                direction: direction,
                selection: selection,
                actions: actions,
                onOpenTrainProperties: onOpenTrainProperties
            )
            .frame(minWidth: Const.minPaneWidth, minHeight: Const.minPaneHeight)
        }
    }

    private struct DiagramPane: View {
        let route: Route
        let timetableID: Timetable.ID
        let diagramViewState: DiagramViewState
        let selection: EditorSelection
        var onOpenTrain: (() -> Void)?

        var body: some View {
            DiagramView(
                route: route,
                timetableID: timetableID,
                diagramViewState: diagramViewState,
                selection: selection,
                onOpenTrain: onOpenTrain
            )
            .frame(minWidth: Const.minPaneWidth, minHeight: Const.minPaneHeight)
        }
    }
}

#Preview {
    TimetableWorkspaceView(
        route: .sample,
        timetableID: Route.sample.timetables[0].id,
        layout: .splitVertically,
        direction: .down,
        diagramViewState: .init(),
        selection: .init(),
        actions: nil
    )
}
