//
//  TopWindowView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2022/12/03.
//

import DiagramCore
import SwiftUI

struct TopView: View {
    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager
    @Environment(\.timetableClipboard) private var clipboard
    @Environment(\.self) private var environment
    @AppStorage(AppStorageKey.pasteShiftMinutes) private var pasteShiftMinutes = 0

    @State private var sidebarSelection: SidebarSelection?
    @State private var layout = EditorLayout.defaultSplit
    @State private var timetableDirection = TrainDirection.down
    @State private var diagramViewState = DiagramViewState()
    @State private var editorSelection = EditorSelection()
    @State private var isInspectorPresented = false
    @State private var focusRequestedInspectorField: FocusableInspectorField?
    @State private var isStationTimeCopyPresented = false
    @State private var editingError: (any Error)?
    @State private var timeShiftDuringDrag: TrainTimeShift?

    private var isDiagramShown: Bool {
        selectedTimetableID != nil && layout.showsDiagram
    }

    private var isTimetableShown: Bool {
        selectedTimetableID != nil && layout.showsTimetable
    }

    private var selectedTimetableID: Timetable.ID? {
        guard case let .timetable(timetableID) = sidebarSelection else { return nil }

        return document.route.timetable(with: timetableID)?.id
    }

    private var printingActions: PrintingActions? {
        guard let selectedTimetableID else { return nil }

        return .init(
            route: document.route,
            timetableID: selectedTimetableID,
            direction: timetableDirection,
            diagramViewState: diagramViewState,
            environment: environment
        )
    }

    private var timetableEditingActions: TimetableEditingActions? {
        guard
            isDocumentEditable,
            let selectedTimetableID
        else { return nil }

        return .init(
            document: document,
            undoManager: undoManager,
            timetableID: selectedTimetableID,
            direction: timetableDirection,
            selection: editorSelection,
            clipboard: clipboard,
            pasteShiftMinutes: pasteShiftMinutes,
            onRequestStationTimeCopy: {
                isStationTimeCopyPresented = true
            },
            onEditingFailure: { error in
                editingError = error
            }
        )
    }

    var body: some View {
        // 読む箇所ごとにずれを適用し直さないよう、1 回だけ求める。
        let displayedRoute = makeDisplayedRoute()

        NavigationSplitView {
            SidebarView(
                route: document.route,
                selection: $sidebarSelection
            )
            .navigationSplitViewColumnWidth(min: 180, ideal: 220)
        } detail: {
            DetailView(
                route: displayedRoute,
                sidebarSelection: sidebarSelection,
                selectedTimetableID: selectedTimetableID,
                layout: layout,
                timetableDirection: timetableDirection,
                diagramViewState: diagramViewState,
                editorSelection: editorSelection,
                actions: timetableEditingActions,
                timeShiftDuringDrag: $timeShiftDuringDrag,
                onOpenTrain: showTimetable,
                onOpenSelectionInspector: { field in
                    isInspectorPresented = true
                    focusRequestedInspectorField = field
                }
            )
            .inspector(isPresented: $isInspectorPresented) {
                let editTarget = isDocumentEditable ? makeEditTarget(route: displayedRoute) : nil

                SelectionInspectorView(
                    trains: selectedTrains(in: displayedRoute),
                    trainTypes: displayedRoute.trainTypes,
                    handlingSummary: editTarget?.makeHandlingSummary(),
                    stationTimeFieldGroup: editTarget?.makeStationTimeFieldGroup(),
                    actions: timetableEditingActions,
                    focusRequestedField: $focusRequestedInspectorField
                )
                .inspectorColumnWidth(min: 240, ideal: 280)
            }
            .toolbar {
                if selectedTimetableID != nil {
                    TimetableToolbar(
                        layout: $layout,
                        timetableDirection: $timetableDirection,
                        diagramViewState: diagramViewState
                    )

                    ToolbarSpacer(.fixed)

                    ToolbarItem {
                        Button {
                            isInspectorPresented.toggle()
                        } label: {
                            Label("SelectionInspector", systemImage: "sidebar.trailing")
                        }
                        .help("SelectionInspectorHelp")
                        #if os(iOS)
                            .keyboardShortcut("i", modifiers: .command)
                        #endif
                    }
                }
            }
        }
        .onChange(of: editorSelection.trainIDs) {
            showTimetableOfSelectedTrains()
        }
        .onChange(of: timetableDirection) {
            guard layout == .timetable else { return }

            let timetable = selectedTimetableID.flatMap(document.route.timetable(with:))
            let trainIDs = Set((timetable?.trains(for: timetableDirection) ?? []).map(\.id))
            editorSelection.selectTrains(editorSelection.trainIDs.intersection(trainIDs))
        }
        .focusedSceneValue(\.timetableEditingActions, timetableEditingActions)
        .focusedSceneValue(\.printingActions, printingActions)
        .focusedSceneValue(\.diagramViewState, isDiagramShown ? diagramViewState : nil)
        .focusedSceneValue(\.editorLayout, selectedTimetableID != nil ? $layout : nil)
        .focusedSceneValue(\.timetableDirection, isTimetableShown ? $timetableDirection : nil)
        .focusedSceneValue(
            \.isInspectorPresented,
            selectedTimetableID != nil ? $isInspectorPresented : nil
        )
        .sheet(isPresented: $isStationTimeCopyPresented) {
            if let timetableEditingActions {
                StationTimeCopySheet(
                    stations: document.route.stations,
                    onCopy: timetableEditingActions.copyTimes
                )
            }
        }
        .alert(
            "CannotEdit",
            isPresented: .init(
                get: { editingError != nil },
                set: { if !$0 { editingError = nil } }
            ),
            presenting: editingError
        ) { _ in
            Button("OK") {}
        } message: { error in
            Text(error.localizedDescription)
        }
        .onChange(of: sidebarSelection) {
            editorSelection.selectTrains([])
        }
        .onChange(of: document.route) {
            let existingTrainIDs = Set(document.route.timetables.flatMap(\.allTrains).map(\.id))
            editorSelection.removeMissingTrains(keeping: existingTrainIDs)
        }
        .onAppear {
            if sidebarSelection == nil {
                sidebarSelection = document.route.timetables.first.map { .timetable($0.id) }
            }
        }
    }

    private func selectedTrains(in route: Route) -> [Train] {
        guard let selectedTimetableID else { return [] }

        let trains = route.timetable(with: selectedTimetableID)?.allTrains ?? []
        return trains.filter { editorSelection.trainIDs.contains($0.id) }
    }

    private func makeDisplayedRoute() -> Route {
        let shiftedRoute = selectedTimetableID.flatMap { timetableID in
            try? timeShiftDuringDrag?.applied(
                to: document.route,
                in: timetableID
            )
        }
        return shiftedRoute ?? document.route
    }

    private func makeEditTarget(route: Route) -> TimetableEditTarget? {
        selectedTimetableID.map { timetableID in
            .init(
                route: route,
                timetableID: timetableID,
                direction: timetableDirection,
                selection: editorSelection
            )
        }
    }

    private func showTimetable() {
        if layout == .diagram {
            layout = .defaultSplit
        }
    }

    private func showTimetableOfSelectedTrains() {
        let directions = Set(selectedTrains(in: document.route).map(\.direction))
        let isSingleDirection = directions.count == 1
        let selectedDirection = directions.first
        guard
            isSingleDirection,
            let selectedDirection,
            selectedDirection != timetableDirection
        else { return }

        timetableDirection = selectedDirection
    }

    private struct DetailView: View {
        let route: Route
        let sidebarSelection: SidebarSelection?
        let selectedTimetableID: Timetable.ID?
        let layout: EditorLayout
        let timetableDirection: TrainDirection
        let diagramViewState: DiagramViewState
        let editorSelection: EditorSelection
        let actions: TimetableEditingActions?
        @Binding var timeShiftDuringDrag: TrainTimeShift?
        let onOpenTrain: () -> Void
        let onOpenSelectionInspector: (FocusableInspectorField?) -> Void

        var body: some View {
            switch sidebarSelection {
            case .routeInfo:
                RouteInfoView(route: route)
            case .stations:
                StationListView(stations: route.stations)
            case .trainTypes:
                TrainTypeListView(trainTypes: route.trainTypes)
            case .timetable:
                if let selectedTimetableID {
                    TimetableWorkspaceView(
                        route: route,
                        timetableID: selectedTimetableID,
                        layout: layout,
                        direction: timetableDirection,
                        diagramViewState: diagramViewState,
                        selection: editorSelection,
                        actions: actions,
                        timeShiftDuringDrag: $timeShiftDuringDrag,
                        onOpenTrain: onOpenTrain,
                        onOpenSelectionInspector: onOpenSelectionInspector
                    )
                } else {
                    NoSelectionView()
                }
            case nil:
                NoSelectionView()
            }
        }
    }

    private struct NoSelectionView: View {
        var body: some View {
            ContentUnavailableView(
                "NoItemsSelected",
                systemImage: "sidebar.left",
                description: Text("NoItemsSelectedSubMessage")
            )
        }
    }

    private struct TimetableToolbar: ToolbarContent {
        @Binding var layout: EditorLayout
        @Binding var timetableDirection: TrainDirection

        let diagramViewState: DiagramViewState

        var body: some ToolbarContent {
            ToolbarItem {
                Picker("Layout", selection: $layout) {
                    ForEach(EditorLayout.allCases, id: \.self) { option in
                        Label(option.title, systemImage: option.systemImage)
                            .help(option.title)
                    }
                }
                .pickerStyle(.segmented)
            }

            if layout.showsTimetable {
                ToolbarItem {
                    Picker("Direction", selection: $timetableDirection) {
                        Text("Down")
                            .help("DownTimetable")
                            .tag(TrainDirection.down)

                        Text("Up")
                            .help("UpTimetable")
                            .tag(TrainDirection.up)
                    }
                    .pickerStyle(.segmented)
                }
            }

            if layout.showsDiagram {
                ToolbarItemGroup {
                    @Bindable var diagramViewState = diagramViewState

                    Toggle(isOn: $diagramViewState.showsDownTrains) {
                        Label("ShowDownTrains", systemImage: "arrow.down.right")
                    }
                    .help("ShowDownTrains")

                    Toggle(isOn: $diagramViewState.showsUpTrains) {
                        Label("ShowUpTrains", systemImage: "arrow.up.right")
                    }
                    .help("ShowUpTrains")
                }

                #if os(iOS)
                    // iOS にはメニューバーがないため、拡大・縮小をツールバーに残す。
                    ToolbarItemGroup {
                        Button(action: diagramViewState.zoomInHorizontally) {
                            Label(
                                "IncreaseWidth",
                                systemImage: "arrow.left.and.line.vertical.and.arrow.right"
                            )
                        }

                        Button(action: diagramViewState.zoomOutHorizontally) {
                            Label(
                                "DecreaseWidth",
                                systemImage: "arrow.right.and.line.vertical.and.arrow.left"
                            )
                        }

                        Button(action: diagramViewState.zoomInVertically) {
                            Label(
                                "IncreaseHeight",
                                systemImage: "arrow.up.and.line.horizontal.and.arrow.down"
                            )
                        }

                        Button(action: diagramViewState.zoomOutVertically) {
                            Label(
                                "DecreaseHeight",
                                systemImage: "arrow.down.and.line.horizontal.and.arrow.up"
                            )
                        }
                    }
                #endif
            }
        }
    }
}

#Preview {
    TopView()
        .environment(\.document, .init())
}
