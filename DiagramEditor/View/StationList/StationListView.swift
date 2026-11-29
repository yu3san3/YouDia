import DiagramCore
import SwiftUI

struct StationListView: View {
    let stations: [Station]

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager

    @State private var selection: Set<Station.ID> = []

    private var selectedIndices: IndexSet {
        IndexSet(stations.indices.filter { selection.contains(stations[$0].id) })
    }

    var body: some View {
        Table(
            stations,
            selection: $selection
        ) {
            TableColumn("StationName") { station in
                CommittingTextField(
                    title: "StationName",
                    text: station.name
                ) { newName in
                    updateStation(
                        station.id,
                        "EditStationName"
                    ) { $0.name = newName }
                }
                .labelsHidden()
            }
            .width(min: 120, ideal: 160)

            TableColumn("StationTimeFormat") { station in
                Picker(
                    "StationTimeFormat",
                    selection: binding(
                        station,
                        \.timeFormat,
                        "ChangeStationTimeFormat"
                    )
                ) {
                    ForEach(
                        Station.TimeFormat.allCases,
                        id: \.self
                    ) { timeFormat in
                        Text(timeFormat.localizedName)
                    }
                }
                .labelsHidden()
            }
            .width(min: 110, ideal: 130)

            TableColumn("StationScale") { station in
                Picker(
                    "StationScale",
                    selection: binding(
                        station,
                        \.scale,
                        "ChangeStationScale"
                    )
                ) {
                    Text("StationScaleNormal")
                        .tag(Station.Scale.normal)

                    Text("StationScaleMajor")
                        .tag(Station.Scale.major)
                }
                .labelsHidden()
            }
            .width(min: 80, ideal: 90)

            TableColumn("BoundaryLine") { station in
                Toggle(
                    "BoundaryLine",
                    isOn: binding(
                        station,
                        \.hasBoundaryLine,
                        "ChangeBoundaryLine"
                    )
                )
                .labelsHidden()
            }
            .width(60)

            TableColumn("DownTrainInfo") { station in
                Toggle(
                    "DownTrainInfo",
                    isOn: trainInfoBinding(
                        station,
                        \.downTrainInfoDisplay
                    )
                )
                .labelsHidden()
            }
            .width(70)

            TableColumn("UpTrainInfo") { station in
                Toggle(
                    "UpTrainInfo",
                    isOn: trainInfoBinding(
                        station,
                        \.upTrainInfoDisplay
                    )
                )
                .labelsHidden()
            }
            .width(70)
        }
        .disabled(!isDocumentEditable)
        .toolbar {
            if isDocumentEditable {
                ToolbarItemGroup {
                    Button(action: insertStation) {
                        Label(
                            "AddStation",
                            systemImage: "plus"
                        )
                    }

                    Button(action: removeSelectedStations) {
                        Label(
                            "DeleteStation",
                            systemImage: "minus"
                        )
                    }
                    .disabled(selection.isEmpty)

                    Button {
                        moveSelectedStations(by: -1)
                    } label: {
                        Label(
                            "MoveUp",
                            systemImage: "arrow.up"
                        )
                    }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                    .disabled(selection.isEmpty)

                    Button {
                        moveSelectedStations(by: 1)
                    } label: {
                        Label(
                            "MoveDown",
                            systemImage: "arrow.down"
                        )
                    }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                    .disabled(selection.isEmpty)

                    Button(action: reverseStations) {
                        Label(
                            "ReverseStations",
                            systemImage: "arrow.up.arrow.down"
                        )
                    }

                    Button(action: moveTimesToShownKindAtSelectedStations) {
                        Label(
                            "NormalizeStationTimes",
                            systemImage: "wand.and.stars"
                        )
                    }
                    .help("NormalizeStationTimesHelp")
                    .disabled(selection.isEmpty)
                }
            }
        }
    }

    private func binding<Value>(
        _ station: Station,
        _ keyPath: WritableKeyPath<Station, Value>,
        _ actionName: LocalizedStringResource
    ) -> Binding<Value> {
        .init(
            get: { station[keyPath: keyPath] },
            set: { newValue in
                updateStation(
                    station.id,
                    actionName
                ) { $0[keyPath: keyPath] = newValue }
            }
        )
    }

    private func trainInfoBinding(
        _ station: Station,
        _ keyPath: WritableKeyPath<Station, Station.TrainInfoDisplay>
    ) -> Binding<Bool> {
        .init(
            get: { station[keyPath: keyPath] == .anytime },
            set: { isShown in
                updateStation(
                    station.id,
                    "ChangeTrainInfoDisplay"
                ) {
                    $0[keyPath: keyPath] = isShown ? .anytime : .never
                }
            }
        )
    }

    private func updateStation(
        _ stationID: Station.ID,
        _ actionName: LocalizedStringResource,
        _ body: @escaping (inout Station) -> Void
    ) {
        try? document.edit(
            actionName,
            undoManager: undoManager
        ) { route in
            try route.updateStation(
                stationID,
                body
            )
        }
    }

    private func insertStation() {
        let index = selectedIndices.last.map { $0 + 1 } ?? stations.count
        let station = Station(name: String(localized: "NewStation"))
        document.edit(
            "AddStation",
            undoManager: undoManager
        ) { route in
            route.insertStation(
                station,
                at: index
            )
        }
        selection = [station.id]
    }

    private func removeSelectedStations() {
        let stationIDs = selection
        document.edit(
            "DeleteStation",
            undoManager: undoManager
        ) { route in
            route.removeStations(stationIDs)
        }
        selection = []
    }

    private func moveSelectedStations(by offset: Int) {
        let stationIDs = selection
        document.edit(
            "MoveStation",
            undoManager: undoManager
        ) { route in
            route.moveStations(
                stationIDs,
                by: offset
            )
        }
    }

    private func moveTimesToShownKindAtSelectedStations() {
        let stationIDs = selection
        try? document.edit(
            "NormalizeStationTimes",
            undoManager: undoManager
        ) { route in
            for stationID in stationIDs {
                try route.moveTimesToShownKind(at: stationID)
            }
        }
    }

    private func reverseStations() {
        document.edit(
            "ReverseStations",
            undoManager: undoManager
        ) { route in
            route.reverseStations()
        }
    }
}

extension Station.TimeFormat {
    var localizedName: LocalizedStringKey {
        switch self {
        case .departure: "StationTimeFormatDeparture"
        case .arrivalAndDeparture: "StationTimeFormatArrivalAndDeparture"
        case .arrivalForDown: "StationTimeFormatArrivalForDown"
        case .arrivalForUp: "StationTimeFormatArrivalForUp"
        }
    }
}

#Preview {
    StationListView(stations: Route.sample.stations)
        .frame(width: 700, height: 300)
}
