import SwiftUI

struct PrintingCommands: Commands {
    @FocusedValue(\.printingActions) private var actions

    var body: some Commands {
        CommandGroup(replacing: .printItem) {
            Button("PrintTimetable") {
                actions?.printTimetable()
            }
            .keyboardShortcut("p", modifiers: .command)
            .disabled(actions == nil)

            Button("PrintDiagram") {
                actions?.printDiagram()
            }
            .keyboardShortcut("p", modifiers: [.command, .shift])
            .disabled(actions == nil)
        }
    }
}
