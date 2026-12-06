import DiagramCore
import SwiftUI

struct StationListView: View {
    let stations: [Station]

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager

    @State private var selection: Set<Station.ID> = []

    private var actions: StationEditingActions? {
        guard isDocumentEditable else { return nil }

        return .init(
            document: document,
            undoManager: undoManager,
            selection: $selection
        )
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
                    editStation(
                        station.id,
                        actionName: "EditStationName"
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
        .contextMenu(forSelectionType: Station.ID.self) { stationIDs in
            if let actions {
                Button("AddStation") {
                    actions.insertStation(after: stationIDs)
                }

                if !stationIDs.isEmpty {
                    Button("DeleteStation") {
                        actions.removeStations(stationIDs)
                    }

                    Button("MoveUp") {
                        actions.moveStations(
                            stationIDs,
                            by: -1
                        )
                    }

                    Button("MoveDown") {
                        actions.moveStations(
                            stationIDs,
                            by: 1
                        )
                    }
                }
            }
        }
        .disabled(!isDocumentEditable)
        .toolbar {
            if let actions {
                ToolbarItemGroup {
                    Button {
                        actions.insertStation(after: selection)
                    } label: {
                        Label(
                            "AddStation",
                            systemImage: "plus"
                        )
                    }

                    Button {
                        actions.removeStations(selection)
                    } label: {
                        Label(
                            "DeleteStation",
                            systemImage: "minus"
                        )
                    }
                    .disabled(selection.isEmpty)

                    Button {
                        actions.moveStations(
                            selection,
                            by: -1
                        )
                    } label: {
                        Label(
                            "MoveUp",
                            systemImage: "arrow.up"
                        )
                    }
                    .disabled(selection.isEmpty)

                    Button {
                        actions.moveStations(
                            selection,
                            by: 1
                        )
                    } label: {
                        Label(
                            "MoveDown",
                            systemImage: "arrow.down"
                        )
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
        .focusedSceneValue(\.stationEditingActions, actions)
    }

    private func binding<Value>(
        _ station: Station,
        _ keyPath: WritableKeyPath<Station, Value>,
        _ actionName: LocalizedStringResource
    ) -> Binding<Value> {
        .init(
            get: { station[keyPath: keyPath] },
            set: { newValue in
                editStation(
                    station.id,
                    actionName: actionName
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
                editStation(
                    station.id,
                    actionName: "ChangeTrainInfoDisplay"
                ) {
                    $0[keyPath: keyPath] = isShown ? .anytime : .never
                }
            }
        )
    }

    private func editStation(
        _ stationID: Station.ID,
        actionName: LocalizedStringResource,
        _ body: @escaping (inout Station) -> Void
    ) {
        try? document.editRoute(
            actionName: actionName,
            undoManager: undoManager
        ) { route in
            try route.updateStation(
                stationID,
                body
            )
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
