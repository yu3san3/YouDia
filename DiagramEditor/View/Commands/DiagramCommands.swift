import SwiftUI

struct DiagramCommands: Commands {
    @FocusedValue(\.diagramViewState) private var diagramViewState

    private var showsTrainLabels: Binding<Bool> {
        .init(
            get: { diagramViewState?.showsTrainLabels ?? false },
            set: { diagramViewState?.showsTrainLabels = $0 }
        )
    }

    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Toggle(
                "ShowTrainLabels",
                isOn: showsTrainLabels
            )
            .keyboardShortcut("l", modifiers: [.command, .option])
            .disabled(diagramViewState == nil)
        }
    }
}
