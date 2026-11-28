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
    let diagramViewState: DiagramViewState
    let selection: EditorSelection
    let scrollPosition: CanvasScrollPosition
    var onOpenTrain: (() -> Void)?

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager

    @State private var geometry: DiagramGeometry?
    @State private var drag: DiagramDrag?
    @State private var hoveredTarget: DiagramHitTarget?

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

    private var cursor: CanvasCursor {
        if drag != nil {
            return .closedHand
        }
        let canDrag = isDocumentEditable && hoveredTarget != nil
        return canDrag ? .openHand : .arrow
    }

    var body: some View {
        ZStack {
            if let geometry {
                let emphasizedTrainIDs = selection.trainIDs.union(
                    [hoveredTarget?.trainID, drag?.trainID].compactMap { $0 }
                )
                let content = DiagramCanvasContent(
                    geometry: geometry,
                    scale: diagramViewState.scale,
                    shownDirections: diagramViewState.shownDirections,
                    emphasizedTrainIDs: emphasizedTrainIDs,
                    trainLabelVisibility: diagramViewState.trainLabelVisibility
                )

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
                            location.region == .body ? content.hitTarget(at: location.point) : nil
                        }
                        if hoveredTarget != target {
                            hoveredTarget = target
                        }
                    },
                    cursor: cursor
                )
            } else {
                ProgressView()
            }
        }
        .task(id: geometryInput) {
            let geometry = await DiagramGeometry.make(geometryInput)
            guard !Task.isCancelled else { return }

            self.geometry = geometry
        }
    }

    private func handle(
        _ event: CanvasPointerEvent,
        content: DiagramCanvasContent
    ) {
        switch event {
        case let .click(location, modifiers, clickCount):
            guard location.region == .body else { return }

            let trainID = content.hitTarget(at: location.point)?.trainID
            if clickCount >= 2, let trainID {
                selection.selectTrain(trainID)
                onOpenTrain?()
            } else if let trainID, !modifiers.isDisjoint(with: [.command, .shift]) {
                selection.toggleTrain(trainID)
            } else {
                selection.selectTrain(trainID)
            }
        case .secondaryClick:
            break
        case let .dragBegan(location, modifiers):
            let target =
                location.region == .body ? content.hitTarget(at: location.point) : nil
            guard
                isDocumentEditable,
                let target
            else { return }

            selection.selectTrain(target.trainID)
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
}

private struct DiagramDrag: Equatable {
    let target: DiagramHitTarget
    let movesOnlyStation: Bool
    let spacing: StationSpacing
    var minutes = 0

    var trainID: Train.ID { target.trainID }

    private var scope: TimeShiftScope {
        guard let stationID = target.stationID else { return .wholeTrain }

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
        diagramViewState: .init(),
        selection: .init(),
        scrollPosition: .init()
    )
}
