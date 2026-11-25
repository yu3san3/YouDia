//
//  DiagramViewState.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2025/03/01.
//

import OuDiaKit
import SwiftUI

@Observable
final class DiagramViewState {
    var scale = DiagramScale(
        horizontal: 10,
        vertical: 10
    )
    var isShowUp = false
    var isShowDown = false
    var selectedTrainID: Train.ID?
    private(set) var hoveredTrainID: Train.ID?

    var emphasizedTrainIDs: Set<Train.ID> {
        Set([selectedTrainID, hoveredTrainID].compactMap { $0 })
    }

    var shownDirections: Set<TrainDirection> {
        let directions: [TrainDirection?] = [
            isShowDown ? .down : nil,
            isShowUp ? .up : nil,
        ]
        return Set(directions.compactMap { $0 })
    }

    /// 列車が変わらない場合は、ポインタが動くたびに描き直さないよう、値を書き換えない。
    func updateHoveredTrainID(_ trainID: Train.ID?) {
        guard hoveredTrainID != trainID else { return }

        hoveredTrainID = trainID
    }
}
