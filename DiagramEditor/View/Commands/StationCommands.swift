import DiagramCore
import SwiftUI

struct StationCommands: Commands {
    @FocusedValue(\.stationEditingActions) private var actions

    private var selectedStationIDs: Set<Station.ID> { actions?.selectedStationIDs ?? [] }

    private var hasSelectedStations: Bool { !selectedStationIDs.isEmpty }

    var body: some Commands {
        CommandMenu("StationMenu") {
            Button("AddStation") {
                actions?.insertStation(after: selectedStationIDs)
            }
            .disabled(actions == nil)

            Button("DeleteStation") {
                actions?.removeStations(selectedStationIDs)
            }
            .disabled(!hasSelectedStations)

            Divider()

            Button("MoveUp") {
                actions?.moveStations(
                    selectedStationIDs,
                    by: -1
                )
            }
            .keyboardShortcut(.upArrow, modifiers: [.command, .option])
            .disabled(!hasSelectedStations)

            Button("MoveDown") {
                actions?.moveStations(
                    selectedStationIDs,
                    by: 1
                )
            }
            .keyboardShortcut(.downArrow, modifiers: [.command, .option])
            .disabled(!hasSelectedStations)

            Button("NormalizeStationTimes") {
                actions?.moveTimesToShownKind(at: selectedStationIDs)
            }
            .disabled(!hasSelectedStations)

            Divider()

            Button("ReverseStations") {
                actions?.reverseStations()
            }
            .disabled(actions == nil)
        }
    }
}
