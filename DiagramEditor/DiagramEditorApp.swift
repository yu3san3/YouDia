//
//  DiagramEditorApp.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2022/12/03.
//

import SwiftUI

@main
struct DiagramEditorApp: App {
    @State private var timetableClipboard = TimetableClipboard()

    var body: some Scene {
        #if os(macOS)
            DocumentGroup(newDocument: { DiagramDocument() }) { file in
                TopView()
                    .environment(\.document, file.document)
                    .environment(\.isDocumentEditable, file.isEditable)
                    .environment(\.timetableClipboard, timetableClipboard)
            }
            .commands {
                StationCommands()
                TimetableCommands()
                PrintingCommands()
                ViewCommands()
            }

            Settings {
                SettingsView()
            }
        #else
            DocumentGroup(viewing: DiagramDocument.self) { file in
                TopView()
                    .environment(\.document, file.document)
                    .environment(\.isDocumentEditable, false)
            }
        #endif
    }
}
