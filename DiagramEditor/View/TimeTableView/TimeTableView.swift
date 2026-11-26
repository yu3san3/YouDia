//
//  TimeTableView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2023/11/10.
//

import OuDiaKit
import SwiftUI

struct TimeTableView: View {
    let stations: [Station]
    let trains: [Train]
    let trainTypes: [TrainType]
    let direction: TrainDirection

    @State private var grid: TimetableGrid?

    private var gridInput: TimetableGrid.Input {
        .init(
            stations: stations,
            trains: trains,
            trainTypes: trainTypes,
            direction: direction
        )
    }

    var body: some View {
        ZStack {
            if let grid {
                FrozenHeaderCanvas(
                    content: TimetableCanvasContent(grid: grid)
                )
            } else {
                ProgressView()
            }
        }
        .task(id: gridInput) {
            let grid = await TimetableGrid.make(gridInput)
            guard !Task.isCancelled else { return }

            self.grid = grid
        }
    }
}

#Preview {
    let route = OuDiaDiagram.sample.route

    TimeTableView(
        stations: route.stations,
        trains: route.timetables[0].down.trains,
        trainTypes: route.trainTypes,
        direction: .down
    )
}
