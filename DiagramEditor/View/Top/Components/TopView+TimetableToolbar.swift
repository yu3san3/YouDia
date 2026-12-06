import DiagramCore
import SwiftUI

extension TopView {
    struct TimetableToolbar: ToolbarContent {
        @Binding var layout: EditorLayout
        @Binding var timetableDirection: TrainDirection

        let diagramViewState: DiagramViewState

        var body: some ToolbarContent {
            ToolbarItem {
                Picker(
                    "Layout",
                    selection: $layout
                ) {
                    ForEach(
                        EditorLayout.allCases,
                        id: \.self
                    ) { option in
                        Label(
                            option.title,
                            systemImage: option.systemImage
                        )
                        .help(option.title)
                    }
                }
                .pickerStyle(.segmented)
            }

            if layout.showsTimetable {
                ToolbarItem {
                    Picker(
                        "Direction",
                        selection: $timetableDirection
                    ) {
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
                        Label(
                            "ShowDownTrains",
                            systemImage: "arrow.down.right"
                        )
                    }
                    .help("ShowDownTrains")

                    Toggle(isOn: $diagramViewState.showsUpTrains) {
                        Label(
                            "ShowUpTrains",
                            systemImage: "arrow.up.right"
                        )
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
    NavigationStack {
        Color.clear
            .toolbar {
                TopView.TimetableToolbar(
                    layout: .constant(.defaultSplit),
                    timetableDirection: .constant(.down),
                    diagramViewState: .init()
                )
            }
    }
}
