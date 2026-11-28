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
    var scale = DiagramScale(
        horizontal: 10,
        vertical: 10
    )
    var showsUpTrains = true
    var showsDownTrains = true
    var showsTrainLabels = true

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
}

extension FocusedValues {
    @Entry var diagramViewState: DiagramViewState?
}
