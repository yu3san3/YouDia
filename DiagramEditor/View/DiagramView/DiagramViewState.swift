//
//  DiagramViewState.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2025/03/01.
//

import DiagramCore
import SwiftUI

@Observable
final class DiagramViewState {
    private static let zoomFactor: CGFloat = pow(2, 1 / 4)

    var scale = DiagramScale(
        horizontal: 10,
        vertical: 10
    )
    var showsUpTrains = true
    var showsDownTrains = true
    var showsTrainLabels = true
    var isKeyboardFocused = false

    var shownDirections: Set<TrainDirection> {
        let directions: [TrainDirection?] = [
            showsDownTrains ? .down : nil,
            showsUpTrains ? .up : nil,
        ]
        return Set(directions.compactMap { $0 })
    }

    var trainLabelVisibility: TrainLabelVisibility {
        showsTrainLabels ? .allTrains : .emphasizedTrainsOnly
    }

    func zoomInHorizontally() {
        scale = scale.scaled(horizontally: Self.zoomFactor)
    }

    func zoomOutHorizontally() {
        scale = scale.scaled(horizontally: 1 / Self.zoomFactor)
    }

    func zoomInVertically() {
        scale = scale.scaled(vertically: Self.zoomFactor)
    }

    func zoomOutVertically() {
        scale = scale.scaled(vertically: 1 / Self.zoomFactor)
    }
}

extension FocusedValues {
    @Entry var diagramViewState: DiagramViewState?
}
