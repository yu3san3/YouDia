//
//  SidebarView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2023/12/03.
//

import DiagramCore
import SwiftUI

struct SidebarView: View {
    let route: Route

    @Binding var selection: SidebarSelection?

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager

    @State private var renamingTimetableID: Timetable.ID?

    var body: some View {
        List(selection: $selection) {
            Section(route.name.isEmpty ? String(localized: "Route") : route.name) {
                Label("RouteInfo", systemImage: "info.circle")
                    .tag(SidebarSelection.routeInfo)

                Label("Station", systemImage: "mappin.and.ellipse")
                    .tag(SidebarSelection.stations)

                Label("TrainType", systemImage: "tram")
                    .tag(SidebarSelection.trainTypes)
            }

            Section("Dia") {
                ForEach(route.timetables) { timetable in
                    TimetableRow(
                        timetable: timetable,
                        isRenaming: renamingTimetableID == timetable.id,
                        onRename: { newName in
                            renamingTimetableID = nil
                            renameTimetable(timetable.id, to: newName)
                        }
                    )
                    .tag(SidebarSelection.timetable(timetable.id))
                    .contextMenu {
                        if isDocumentEditable {
                            Button("RenameDia") {
                                renamingTimetableID = timetable.id
                            }

                            Button("DuplicateDia") {
                                duplicateTimetable(timetable)
                            }

                            Divider()

                            Button("DeleteDia", role: .destructive) {
                                removeTimetable(timetable.id)
                            }
                            .disabled(route.timetables.count <= 1)
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            if isDocumentEditable {
                HStack {
                    Button(action: appendTimetable) {
                        Label("AddDia", systemImage: "plus")
                    }
                    .buttonStyle(.borderless)

                    Spacer()
                }
                .padding(8)
            }
        }
    }

    private func appendTimetable() {
        var newTimetableID: Timetable.ID?
        document.editRoute(
            actionName: "AddDia",
            undoManager: undoManager
        ) { route in
            newTimetableID = route.appendTimetable(named: String(localized: "NewDia"))
        }
        if let newTimetableID {
            selection = .timetable(newTimetableID)
            renamingTimetableID = newTimetableID
        }
    }

    private func duplicateTimetable(_ timetable: Timetable) {
        var newTimetableID: Timetable.ID?
        try? document.editRoute(
            actionName: "DuplicateDia",
            undoManager: undoManager
        ) { route in
            newTimetableID = try route.duplicateTimetable(
                timetable.id,
                named: String(localized: "CopyOf \(timetable.name)")
            )
        }
        if let newTimetableID {
            selection = .timetable(newTimetableID)
        }
    }

    private func removeTimetable(_ timetableID: Timetable.ID) {
        do {
            try document.editRoute(
                actionName: "DeleteDia",
                undoManager: undoManager
            ) { route in
                try route.removeTimetable(timetableID)
            }
        } catch {
            return
        }
        if selection == .timetable(timetableID) {
            selection = route.timetables.first { $0.id != timetableID }.map { .timetable($0.id) }
        }
    }

    private func renameTimetable(
        _ timetableID: Timetable.ID,
        to name: String
    ) {
        try? document.editRoute(
            actionName: "RenameDia",
            undoManager: undoManager
        ) { route in
            try route.renameTimetable(timetableID, to: name)
        }
    }

    private struct TimetableRow: View {
        let timetable: Timetable
        let isRenaming: Bool
        let onRename: (String) -> Void

        @State private var draftName = ""
        @FocusState private var isFocused: Bool

        var body: some View {
            if isRenaming {
                TextField("DiaName", text: $draftName)
                    .focused($isFocused)
                    .focusedValue(\.isEditingText, isFocused)
                    .onAppear {
                        draftName = timetable.name
                        isFocused = true
                    }
                    .onSubmit {
                        onRename(draftName)
                    }
                    .onChange(of: isFocused) {
                        if !isFocused {
                            onRename(draftName)
                        }
                    }
            } else {
                Label(timetable.name, systemImage: "calendar")
            }
        }
    }
}

#Preview {
    SidebarView(
        route: .sample,
        selection: .constant(nil)
    )
}
