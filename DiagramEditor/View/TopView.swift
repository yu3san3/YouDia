//
//  TopWindowView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2022/12/03.
//

import OuDiaKit
import SwiftUI

struct TopView: View {
    @Environment(\.document) private var document

    @State private var viewStatus: SidebarView.ViewStatus = .none

    @State private var diagramViewState = DiagramViewState()

    var body: some View {
        NavigationSplitView {
            SidebarView(viewStatus: $viewStatus)
        } detail: {
            switch viewStatus {
            case .none:
                VStack {
                    Text("NoItemsSelected")

                    Text("NoItemsSelectedSubMessage")
                        .font(.caption)
                }
            case .station:
                Text("駅ビュー")
            case .trainType:
                Text("列車種別ビュー")
            case let .downTimetable(trains):
                TimeTableView(
                    stations: document.stations,
                    trains: trains,
                    trainTypes: document.route.trainTypes,
                    direction: .down
                )
                .id(viewStatus)
                .padding(3)
            case let .upTimetable(trains):
                TimeTableView(
                    stations: document.stations,
                    trains: trains,
                    trainTypes: document.route.trainTypes,
                    direction: .up
                )
                .id(viewStatus)
                .padding(3)
            case let .diagram(timetable):
                DiagramView(
                    route: document.route,
                    timetable: timetable,
                    diagramViewState: diagramViewState
                )
                .id(viewStatus)
                .padding(3)
            }
        }
        .toolbar {
            if case .diagram = viewStatus {
                ToolbarItemGroup {
                    @Bindable var diagramViewState = diagramViewState

                    Toggle(isOn: $diagramViewState.isShowUp) {
                        Image(systemName: "arrow.up.right")
                    }

                    Toggle(isOn: $diagramViewState.isShowDown) {
                        Image(systemName: "arrow.down.right")
                    }
                }
                ToolbarItemGroup {
                    Button {
                        diagramViewState.scale = diagramViewState.scale.scaled(horizontally: 2)
                    } label: {
                        Label(
                            "IncreaseWidth",
                            systemImage: "arrow.left.and.line.vertical.and.arrow.right"
                        )
                    }

                    Button {
                        diagramViewState.scale = diagramViewState.scale.scaled(horizontally: 0.5)
                    } label: {
                        Label(
                            "DecreaseWidth",
                            systemImage: "arrow.right.and.line.vertical.and.arrow.left"
                        )
                    }

                    Button {
                        diagramViewState.scale = diagramViewState.scale.scaled(vertically: 2)
                    } label: {
                        Label(
                            "IncreaseHeight",
                            systemImage: "arrow.up.and.line.horizontal.and.arrow.down"
                        )
                    }

                    Button {
                        diagramViewState.scale = diagramViewState.scale.scaled(vertically: 0.5)
                    } label: {
                        Label(
                            "DecreaseHeight",
                            systemImage: "arrow.down.and.line.horizontal.and.arrow.up"
                        )
                    }
                }
            }
        }
    }
}

#Preview {
    TopView()
        .environment(\.document, .init())
}
