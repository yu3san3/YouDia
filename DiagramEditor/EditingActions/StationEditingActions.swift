import DiagramCore
import SwiftUI

@MainActor
struct StationEditingActions {
    private let document: DiagramDocument
    private let undoManager: UndoManager?
    private let selection: Binding<Set<Station.ID>>

    var selectedStationIDs: Set<Station.ID> { selection.wrappedValue }

    init(
        document: DiagramDocument,
        undoManager: UndoManager?,
        selection: Binding<Set<Station.ID>>
    ) {
        self.document = document
        self.undoManager = undoManager
        self.selection = selection
    }

    /// `stationIDs` のうち最後の駅の後ろに足す。`stationIDs` が空なら末尾に足す。
    func insertStation(after stationIDs: Set<Station.ID>) {
        let stations = document.route.stations
        let lastIndex = stations.lastIndex { stationIDs.contains($0.id) }
        let index = lastIndex.map { $0 + 1 } ?? stations.count
        let station = Station(name: String(localized: "NewStation"))
        document.editRoute(
            actionName: "AddStation",
            undoManager: undoManager
        ) { route in
            route.insertStation(
                station,
                at: index
            )
        }
        selection.wrappedValue = [station.id]
    }

    func removeStations(_ stationIDs: Set<Station.ID>) {
        document.editRoute(
            actionName: "DeleteStation",
            undoManager: undoManager
        ) { route in
            route.removeStations(stationIDs)
        }
        selection.wrappedValue.subtract(stationIDs)
    }

    func moveStations(
        _ stationIDs: Set<Station.ID>,
        by offset: Int
    ) {
        document.editRoute(
            actionName: "MoveStation",
            undoManager: undoManager
        ) { route in
            route.moveStations(
                stationIDs,
                by: offset
            )
        }
    }

    func moveTimesToShownKind(at stationIDs: Set<Station.ID>) {
        // 駅の追加を取り消すと、消えた駅が選択に残る。今ある駅に絞るため、駅が見つからずに失敗することはない。
        let existingStationIDs = stationIDs.filter { document.route.station(with: $0) != nil }
        try? document.editRoute(
            actionName: "NormalizeStationTimes",
            undoManager: undoManager
        ) { route in
            for stationID in existingStationIDs {
                try route.moveTimesToShownKind(at: stationID)
            }
        }
    }

    func reverseStations() {
        document.editRoute(
            actionName: "ReverseStations",
            undoManager: undoManager
        ) { route in
            route.reverseStations()
        }
    }
}

extension FocusedValues {
    @Entry var stationEditingActions: StationEditingActions?
}
