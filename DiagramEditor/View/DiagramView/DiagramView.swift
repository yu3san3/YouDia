//
//  DiagramView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2023/12/08.
//

import DiagramCore
import SwiftUI

struct DiagramView: View {
    let route: Route
    let timetableID: Timetable.ID
    let timetableDirection: TrainDirection
    let diagramViewState: DiagramViewState
    let selection: EditorSelection
    let scrollPosition: CanvasScrollPosition
    let actions: TimetableEditingActions?
    var onOpenTrain: (() -> Void)?

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager

    @State private var geometry: DiagramGeometry?
    @State private var drag: DiagramDrag?
    @State private var hoveredTarget: DiagramHitTarget?
    @State private var hoveredCell: TimetableCell?
    @State private var revealRequest: CanvasRevealRequest?
    @State private var cellFocusedOnCanvas: TimetableCell?
    @State private var needsReveal = false

    private var geometryInput: DiagramGeometry.Input {
        guard let drag else {
            return .init(
                route: route,
                timetableID: timetableID
            )
        }

        var previewRoute = route
        try? drag.apply(
            to: &previewRoute,
            timetableID: timetableID
        )
        return .init(
            route: previewRoute,
            timetableID: timetableID,
            spacing: drag.spacing
        )
    }

    private var shownHoveredCell: TimetableCell? {
        guard
            drag == nil,
            let hoveredCell,
            selection.trainIDs.contains(hoveredCell.trainID)
        else { return nil }

        return hoveredCell
    }

    private var cursor: CanvasCursor {
        if drag != nil {
            return .closedHand
        }
        return canDrag(hoveredTarget) ? .openHand : .arrow
    }

    var body: some View {
        ZStack {
            if let geometry {
                let content = makeContent(geometry: geometry)

                FrozenHeaderCanvas(
                    content: content,
                    scrollPosition: scrollPosition,
                    initialOffset: content.offset(leftAlignedTo: route.diagramStartTime),
                    onMagnify: { factor in
                        diagramViewState.scale = diagramViewState.scale.scaled(
                            horizontally: factor,
                            vertically: factor
                        )
                    },
                    onPointerEvent: { event in
                        handle(
                            event,
                            content: content
                        )
                    },
                    onHover: { location in
                        let target = location.flatMap { location in
                            hitTarget(
                                at: location,
                                in: content
                            )
                        }
                        if hoveredTarget != target {
                            hoveredTarget = target
                        }
                        let bodyPoint = location.flatMap { $0.region == .body ? $0.point : nil }
                        let cell = bodyPoint.flatMap { point in
                            content.nearestCell(
                                to: point,
                                ofTrains: selection.trainIDs
                            )
                        }
                        if hoveredCell != cell {
                            hoveredCell = cell
                        }
                    },
                    onKeyPress: handle,
                    onFocusChange: { isFocused in
                        diagramViewState.isKeyboardFocused = isFocused
                    },
                    cursor: cursor,
                    revealRequest: revealRequest
                )
            } else {
                ProgressView()
            }
        }
        .task(id: geometryInput) {
            let geometry = await DiagramGeometry.make(geometryInput)
            guard !Task.isCancelled else { return }

            self.geometry = geometry
            if needsReveal {
                revealFocusedCell()
            }
        }
        .onDisappear {
            diagramViewState.isKeyboardFocused = false
        }
        .onChange(of: selection.focusedCell) {
            let isFocusedOnCanvas = selection.focusedCell == cellFocusedOnCanvas
            cellFocusedOnCanvas = nil
            guard !isFocusedOnCanvas else { return }

            revealFocusedCell()
        }
    }

    private func makeContent(geometry: DiagramGeometry) -> DiagramCanvasContent {
        let emphasizedTrainIDs = selection.trainIDs.union(
            [hoveredTarget?.trainID, drag?.trainID].compactMap { $0 }
        )
        return .init(
            geometry: geometry,
            scale: diagramViewState.scale,
            shownDirections: diagramViewState.shownDirections,
            emphasizedTrainIDs: emphasizedTrainIDs,
            trainLabelVisibility: diagramViewState.trainLabelVisibility,
            focusedCell: selection.focusedCell,
            hoveredCell: shownHoveredCell
        )
    }

    private func revealFocusedCell() {
        guard drag == nil else { return }

        let rect = geometry.flatMap { geometry in
            selection.focusedCell.flatMap { cell in
                makeContent(geometry: geometry).rectToReveal(for: cell)
            }
        }
        guard let rect else {
            let focusedTrainID = selection.focusedCell?.trainID
            let hasTrainPath = geometry?.trainPaths.contains { $0.id == focusedTrainID } ?? false
            needsReveal = !hasTrainPath
            return
        }

        needsReveal = false
        revealRequest = .init(
            id: (revealRequest?.id ?? 0) + 1,
            bodyRect: rect,
            placement: .nearestEdge
        )
    }

    private func handle(
        _ event: CanvasPointerEvent,
        content: DiagramCanvasContent
    ) {
        switch event {
        case let .click(location, modifiers, clickCount):
            guard location.region == .body else { return }

            let target = hitTarget(
                at: location,
                in: content
            )
            let isSingleClick = clickCount < 2
            let togglesSelection = !modifiers.isDisjoint(with: [.command, .shift])
            if isSingleClick, let target, togglesSelection {
                selection.toggleTrain(target.trainID)
            } else {
                select(target)
            }
            let opensTrain = !isSingleClick && target != nil
            if opensTrain {
                onOpenTrain?()
            }
        case .secondaryClick:
            break
        case let .dragBegan(location, modifiers):
            let target = hitTarget(
                at: location,
                in: content
            )
            guard
                canDrag(target),
                let target
            else { return }

            select(target)
            drag = .init(
                target: target,
                movesOnlyStation: modifiers.contains(.option),
                spacing: StationSpacing(route: route)
            )
        case let .dragChanged(translation, _):
            let minutes = Int((translation.width / content.scale.horizontal).rounded())
            if drag?.minutes != minutes {
                drag?.minutes = minutes
            }
        case let .dragEnded(translation, _):
            guard var drag else { return }

            drag.minutes = Int((translation.width / content.scale.horizontal).rounded())
            self.drag = nil
            guard drag.minutes != 0 else { return }

            try? document.edit("MoveTrain", undoManager: undoManager) { route in
                try drag.apply(
                    to: &route,
                    timetableID: timetableID
                )
            }
        case .dragCancelled:
            drag = nil
        }
    }

    private func hitTarget(
        at location: CanvasLocation,
        in content: DiagramCanvasContent
    ) -> DiagramHitTarget? {
        guard location.region == .body else { return nil }

        return content.hitTarget(
            at: location.point,
            preferring: selection.trainIDs
        )
    }

    /// 選択中の列車だけをドラッグできる。
    private func canDrag(_ target: DiagramHitTarget?) -> Bool {
        let isTargetSelected = target.map { selection.trainIDs.contains($0.trainID) } ?? false
        return isDocumentEditable && isTargetSelected
    }

    /// 時刻表に行がある種別の点だけが `.cell` になるため、ここでは表示中の向きの列車かだけを確かめる。
    private func select(_ target: DiagramHitTarget?) {
        let cell = target?.cell
        let trainsInTimetable =
            route.timetable(with: timetableID)?.trains(for: timetableDirection) ?? []
        let isTrainInTimetable = trainsInTimetable.contains { $0.id == cell?.trainID }
        guard
            let cell,
            isTrainInTimetable
        else {
            selection.selectTrainClearingFocus(target?.trainID)
            return
        }

        cellFocusedOnCanvas = cell
        selection.focus(cell)
    }

    private func handle(_ keyPress: CanvasKeyPress) -> KeyPress.Result {
        let minutes =
            switch keyPress.key {
            case .leftArrow: -1
            case .rightArrow: 1
            default: 0
            }
        let hasNoOtherModifiers = keyPress.modifiers.isSubset(of: [.option])
        guard
            minutes != 0,
            hasNoOtherModifiers,
            drag == nil,
            let actions,
            actions.hasSelectedTrains
        else { return .ignored }

        let movesOnlyStation = keyPress.modifiers.contains(.option)
        if actions.hasFocusedCell {
            let scope: FocusedTimeShiftScope =
                movesOnlyStation ? .focusedStationOnly : .focusedStationAndLater
            actions.shiftTimes(
                by: minutes,
                scope: scope
            )
            return .handled
        }
        guard !movesOnlyStation else { return .ignored }

        actions.shiftWholeTrainTimes(by: minutes)
        return .handled
    }
}

private struct DiagramDrag: Equatable {
    let target: DiagramHitTarget
    let movesOnlyStation: Bool
    let spacing: StationSpacing
    var minutes = 0

    var trainID: Train.ID { target.trainID }

    private var scope: TimeShiftScope {
        guard let stationID = target.cell?.stationID else { return .wholeTrain }

        return movesOnlyStation ? .stationOnly(stationID) : .stationAndLater(stationID)
    }

    func apply(
        to route: inout Route,
        timetableID: Timetable.ID
    ) throws {
        try route.shiftTimes(
            ofTrain: target.trainID,
            in: timetableID,
            by: minutes,
            scope: scope
        )
    }
}

#Preview {
    DiagramView(
        route: .sample,
        timetableID: Route.sample.timetables[0].id,
        timetableDirection: .down,
        diagramViewState: .init(),
        selection: .init(),
        scrollPosition: .init(),
        actions: nil
    )
}
