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
    @Binding var timeShiftDuringDrag: TrainTimeShift?
    var onOpenTrain: (() -> Void)?

    @Environment(\.isDocumentEditable) private var isDocumentEditable

    @State private var geometry: DiagramGeometry?
    @State private var spacingDuringDrag: StationSpacing?
    @State private var hoveredTarget: DiagramHitTarget?
    @State private var hoveredCell: TimetableCell?
    @State private var revealRequest: CanvasRevealRequest?
    @State private var cellFocusedOnCanvas: TimetableCell?
    @State private var needsReveal = false

    private var geometryInput: DiagramGeometry.Input {
        .init(
            route: route,
            timetableID: timetableID,
            spacing: spacingDuringDrag
        )
    }

    private var shownHoveredCell: TimetableCell? {
        guard
            timeShiftDuringDrag == nil,
            let hoveredCell,
            selection.trainIDs.contains(hoveredCell.trainID)
        else { return nil }

        return hoveredCell
    }

    /// ドラッグを終えたときに時刻をずらす列車が消えていないよう、ドラッグ中は使えなくする。
    private var pasteboardActions: CanvasPasteboardActions? {
        let isDragging = timeShiftDuringDrag != nil
        guard
            let actions,
            !isDragging
        else { return nil }

        return .init(
            canCopy: actions.hasSelectedTrains,
            canCut: actions.hasSelectedTrains,
            canPaste: actions.canPasteTrains,
            copy: actions.copyTrainsInBothDirections,
            cut: actions.cutTrainsInBothDirections,
            paste: actions.pasteTrains
        )
    }

    private var cursor: CanvasCursor {
        if timeShiftDuringDrag != nil {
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
                        handlePointerEvent(
                            event,
                            content: content
                        )
                    },
                    onHover: { location in
                        handleHover(
                            at: location,
                            content: content
                        )
                    },
                    onKeyPress: handleKeyPress,
                    onFocusChange: { isFocused in
                        diagramViewState.isKeyboardFocused = isFocused
                    },
                    cursor: cursor,
                    revealRequest: revealRequest,
                    pasteboardActions: pasteboardActions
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
            resetDragState()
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
            [hoveredTarget?.trainID].compactMap { $0 }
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
        guard timeShiftDuringDrag == nil else { return }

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

    private func handlePointerEvent(
        _ event: CanvasPointerEvent,
        content: DiagramCanvasContent
    ) {
        switch event {
        case let .click(location, modifiers, clickCount):
            handleClick(
                at: location,
                modifiers: modifiers,
                clickCount: clickCount,
                content: content
            )

        case .secondaryClick:
            break

        case let .dragBegan(location, modifiers):
            beginDrag(
                at: location,
                modifiers: modifiers,
                content: content
            )

        case let .dragChanged(translation, _):
            continueDrag(
                translation: translation,
                content: content
            )

        case let .dragEnded(translation, _):
            endDrag(
                translation: translation,
                content: content
            )

        case .dragCancelled:
            resetDragState()
        }
    }

    private func handleClick(
        at location: CanvasLocation,
        modifiers: CanvasModifiers,
        clickCount: Int,
        content: DiagramCanvasContent
    ) {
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
    }

    private func beginDrag(
        at location: CanvasLocation,
        modifiers: CanvasModifiers,
        content: DiagramCanvasContent
    ) {
        let target = hitTarget(
            at: location,
            in: content
        )
        guard
            canDrag(target),
            let target
        else { return }

        let keepsSelection = selection.trainIDs.count > 1
        if !keepsSelection {
            select(target)
        }
        timeShiftDuringDrag = makeTimeShift(
            from: target.cell?.stationTimeReference,
            limitsToStation: modifiers.contains(.option)
        )
        spacingDuringDrag = StationSpacing(route: route)
    }

    private func continueDrag(
        translation: CGSize,
        content: DiagramCanvasContent
    ) {
        let minutes = Int((translation.width / content.scale.horizontal).rounded())
        if timeShiftDuringDrag?.minutes != minutes {
            timeShiftDuringDrag?.minutes = minutes
        }
    }

    private func endDrag(
        translation: CGSize,
        content: DiagramCanvasContent
    ) {
        guard var timeShift = timeShiftDuringDrag else { return }

        timeShift.minutes = Int((translation.width / content.scale.horizontal).rounded())
        resetDragState()
        guard timeShift.minutes != 0 else { return }

        actions?.shiftTimes(timeShift)
    }

    private func handleHover(
        at location: CanvasLocation?,
        content: DiagramCanvasContent
    ) {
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
    }

    private func resetDragState() {
        timeShiftDuringDrag = nil
        spacingDuringDrag = nil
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

    private func handleKeyPress(_ keyPress: CanvasKeyPress) -> KeyPress.Result {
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
            timeShiftDuringDrag == nil,
            let actions
        else { return .ignored }

        let reference = selection.focusedCell?.stationTimeReference
        let limitsToStation = keyPress.modifiers.contains(.option)
        let hasStationToLimit = reference != nil || !limitsToStation
        var timeShift = makeTimeShift(
            from: reference,
            limitsToStation: limitsToStation
        )
        timeShift.minutes = minutes
        let hasTrainsToShift = !timeShift.trainIDs.isEmpty
        guard
            hasStationToLimit,
            hasTrainsToShift
        else { return .ignored }

        actions.shiftTimes(timeShift)
        return .handled
    }

    private func makeTimeShift(
        from reference: StationTimeReference?,
        limitsToStation: Bool
    ) -> TrainTimeShift {
        let scope: TimeShiftScope =
            switch (reference, limitsToStation) {
            case (nil, _): .wholeTrain
            case let (reference?, true): .timeAndLaterInStation(reference)
            case let (reference?, false): .timeAndLater(reference)
            }
        let trains = route.timetable(with: timetableID)?.allTrains ?? []
        let shownSelectedTrainIDs = trains.filter { train in
            selection.trainIDs.contains(train.id)
                && diagramViewState.shownDirections.contains(train.direction)
        }
        .map(\.id)
        return .init(
            trainIDs: Set(shownSelectedTrainIDs),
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
        actions: nil,
        timeShiftDuringDrag: .constant(nil)
    )
}
