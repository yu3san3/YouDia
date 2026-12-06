import DiagramCore
import SwiftUI

struct TimetableWorkspaceView: View {
    private enum Const {
        static let minPaneWidth: CGFloat = 200
        static let minPaneHeight: CGFloat = 120
        @MainActor static let splitCoordinateSpace =
            NamedCoordinateSpace.named("TimetableWorkspaceSplit")
    }

    let route: Route
    let timetableID: Timetable.ID
    let layout: EditorLayout
    let direction: TrainDirection
    let diagramViewState: DiagramViewState
    let selection: EditorSelection
    let actions: TimetableEditingActions?
    @Binding var timeShiftDuringDrag: TrainTimeShift?
    var onOpenTrain: (() -> Void)?
    var onOpenSelectionInspector: ((FocusableInspectorField?) -> Void)?

    @State private var timetableFraction: CGFloat = 0.5
    @State private var timetableScrollPosition = CanvasScrollPosition()
    @State private var diagramScrollPosition = CanvasScrollPosition()

    private var splitAxis: Axis {
        layout == .splitHorizontally ? .horizontal : .vertical
    }

    private var stackLayout: AnyLayout {
        splitAxis == .horizontal
            ? AnyLayout(HStackLayout(spacing: 0))
            : AnyLayout(VStackLayout(spacing: 0))
    }

    private var showsTimetable: Bool { layout != .diagram }

    private var showsDiagram: Bool { layout != .timetable }

    private var isSplit: Bool { showsTimetable && showsDiagram }

    private var splitsHorizontally: Bool { isSplit && splitAxis == .horizontal }

    private var splitsVertically: Bool { isSplit && splitAxis == .vertical }

    private var minWidth: CGFloat {
        splitsHorizontally
            ? Const.minPaneWidth * 2 + PaneDivider.thickness
            : Const.minPaneWidth
    }

    private var minHeight: CGFloat {
        splitsVertically
            ? Const.minPaneHeight * 2 + PaneDivider.thickness
            : Const.minPaneHeight
    }

    var body: some View {
        GeometryReader { proxy in
            let split = PaneSplit(
                totalLength: splitAxis == .horizontal ? proxy.size.width : proxy.size.height,
                dividerThickness: PaneDivider.thickness,
                minPaneLength: splitAxis == .horizontal ? Const.minPaneWidth : Const.minPaneHeight
            )
            let timetableLength = split.firstPaneLength(fraction: timetableFraction)

            stackLayout {
                if showsTimetable {
                    TimetablePane(
                        route: route,
                        timetableID: timetableID,
                        direction: direction,
                        selection: selection,
                        actions: actions,
                        scrollPosition: timetableScrollPosition,
                        onOpenSelectionInspector: onOpenSelectionInspector
                    )
                    .frame(
                        width: splitsHorizontally ? timetableLength : nil,
                        height: splitsVertically ? timetableLength : nil
                    )
                }

                if isSplit {
                    PaneDivider(
                        axis: splitAxis,
                        coordinateSpace: Const.splitCoordinateSpace,
                        onDrag: { dividerStart in
                            timetableFraction = split.fraction(firstPaneLength: dividerStart)
                        }
                    )
                }

                if showsDiagram {
                    DiagramPane(
                        route: route,
                        timetableID: timetableID,
                        timetableDirection: direction,
                        diagramViewState: diagramViewState,
                        selection: selection,
                        actions: actions,
                        scrollPosition: diagramScrollPosition,
                        timeShiftDuringDrag: $timeShiftDuringDrag,
                        onOpenTrain: onOpenTrain
                    )
                }
            }
            .coordinateSpace(Const.splitCoordinateSpace)
        }
        .frame(minWidth: minWidth, minHeight: minHeight)
    }

    private struct TimetablePane: View {
        let route: Route
        let timetableID: Timetable.ID
        let direction: TrainDirection
        let selection: EditorSelection
        let actions: TimetableEditingActions?
        let scrollPosition: CanvasScrollPosition
        var onOpenSelectionInspector: ((FocusableInspectorField?) -> Void)?

        var body: some View {
            TimeTableView(
                route: route,
                timetableID: timetableID,
                direction: direction,
                selection: selection,
                actions: actions,
                scrollPosition: scrollPosition,
                onOpenSelectionInspector: onOpenSelectionInspector
            )
            .frame(minWidth: Const.minPaneWidth, minHeight: Const.minPaneHeight)
        }
    }

    private struct DiagramPane: View {
        let route: Route
        let timetableID: Timetable.ID
        let timetableDirection: TrainDirection
        let diagramViewState: DiagramViewState
        let selection: EditorSelection
        let actions: TimetableEditingActions?
        let scrollPosition: CanvasScrollPosition
        @Binding var timeShiftDuringDrag: TrainTimeShift?
        var onOpenTrain: (() -> Void)?

        var body: some View {
            DiagramView(
                route: route,
                timetableID: timetableID,
                timetableDirection: timetableDirection,
                diagramViewState: diagramViewState,
                selection: selection,
                scrollPosition: scrollPosition,
                actions: actions,
                timeShiftDuringDrag: $timeShiftDuringDrag,
                onOpenTrain: onOpenTrain
            )
            .frame(minWidth: Const.minPaneWidth, minHeight: Const.minPaneHeight)
        }
    }

    private struct PaneDivider: View {
        private enum Const {
            static let lineThickness: CGFloat = 1
        }

        static let thickness: CGFloat = 8

        let axis: Axis
        let coordinateSpace: NamedCoordinateSpace
        let onDrag: (CGFloat) -> Void

        var body: some View {
            ZStack {
                FrozenHeaderCanvas.backgroundColor

                Rectangle()
                    .fill(.separator)
                    .frame(
                        width: axis == .horizontal ? Const.lineThickness : nil,
                        height: axis == .vertical ? Const.lineThickness : nil
                    )
            }
            .frame(
                width: axis == .horizontal ? Self.thickness : nil,
                height: axis == .vertical ? Self.thickness : nil
            )
            .contentShape(Rectangle())
            #if os(macOS)
                .pointerStyle(axis == .horizontal ? .columnResize : .rowResize)
            #endif
            .gesture(
                DragGesture(
                    minimumDistance: 0,
                    coordinateSpace: coordinateSpace
                )
                .onChanged { value in
                    let pointerPosition = axis == .horizontal ? value.location.x : value.location.y
                    onDrag(pointerPosition - Self.thickness / 2)
                }
            )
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
        actions: nil,
        timeShiftDuringDrag: .constant(nil)
    )
}
