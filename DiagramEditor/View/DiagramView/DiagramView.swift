//
//  DiagramView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2023/12/08.
//

import OuDiaKit
import SwiftUI

struct DiagramView: View {
    let route: Route
    let timetable: Timetable
    let diagramViewState: DiagramViewState

    @State private var geometry: DiagramGeometry?

    private var geometryInput: DiagramGeometry.Input {
        .init(
            route: route,
            timetable: timetable
        )
    }

    var body: some View {
        ZStack {
            if let geometry {
                let content = DiagramCanvasContent(
                    geometry: geometry,
                    scale: diagramViewState.scale,
                    shownDirections: diagramViewState.shownDirections,
                    emphasizedTrainIDs: diagramViewState.emphasizedTrainIDs
                )

                FrozenHeaderCanvas(
                    content: content,
                    onMagnify: { factor in
                        diagramViewState.scale = diagramViewState.scale.scaled(
                            horizontally: factor,
                            vertically: factor
                        )
                    },
                    onTapBody: { point in
                        diagramViewState.selectedTrainID = content.trainID(at: point)
                    },
                    onHoverBody: { point in
                        diagramViewState.updateHoveredTrainID(point.flatMap(content.trainID))
                    }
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
}

#Preview {
    let diagramViewState = DiagramViewState()
    diagramViewState.isShowDown = true
    diagramViewState.isShowUp = true

    return DiagramView(
        route: OuDiaDiagram.sample.route,
        timetable: OuDiaDiagram.sample.route.timetables[1],
        diagramViewState: diagramViewState
    )
}
