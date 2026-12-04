import DiagramCore
import SwiftUI

struct ViewCommands: Commands {
    @FocusedValue(\.editorLayout) private var layout
    @FocusedValue(\.timetableDirection) private var timetableDirection
    @FocusedValue(\.isInspectorPresented) private var isInspectorPresented
    @FocusedValue(\.diagramViewState) private var diagramViewState

    /// メニューのショートカットは入力欄や時刻表より先にキーを受け取るため、ダイヤグラムを操作している間だけ有効にする。
    private var canZoom: Bool { diagramViewState?.isKeyboardFocused ?? false }

    var body: some Commands {
        CommandGroup(after: .toolbar) {
            Picker(
                "Layout",
                selection: layout ?? .constant(.splitVertically)
            ) {
                ForEach(EditorLayout.allCases, id: \.self) { option in
                    Label(option.title, systemImage: option.systemImage)
                }
            }
            .pickerStyle(.inline)
            .disabled(layout == nil)

            Divider()

            Picker(
                "Direction",
                selection: timetableDirection ?? .constant(.down)
            ) {
                Text("DownTimetable")
                    .tag(TrainDirection.down)

                Text("UpTimetable")
                    .tag(TrainDirection.up)
            }
            .pickerStyle(.inline)
            .disabled(timetableDirection == nil)

            Divider()

            Toggle(
                "ShowDownTrains",
                isOn: diagramViewStateBinding(\.showsDownTrains)
            )
            .disabled(diagramViewState == nil)

            Toggle(
                "ShowUpTrains",
                isOn: diagramViewStateBinding(\.showsUpTrains)
            )
            .disabled(diagramViewState == nil)

            Toggle(
                "ShowTrainLabels",
                isOn: diagramViewStateBinding(\.showsTrainLabels)
            )
            .keyboardShortcut("l", modifiers: [.command, .option])
            .disabled(diagramViewState == nil)

            Divider()

            Button("IncreaseWidth") {
                diagramViewState?.zoomInHorizontally()
            }
            .keyboardShortcut(.rightArrow, modifiers: .shift)
            .disabled(!canZoom)

            Button("DecreaseWidth") {
                diagramViewState?.zoomOutHorizontally()
            }
            .keyboardShortcut(.leftArrow, modifiers: .shift)
            .disabled(!canZoom)

            Button("IncreaseHeight") {
                diagramViewState?.zoomInVertically()
            }
            .keyboardShortcut(.downArrow, modifiers: .shift)
            .disabled(!canZoom)

            Button("DecreaseHeight") {
                diagramViewState?.zoomOutVertically()
            }
            .keyboardShortcut(.upArrow, modifiers: .shift)
            .disabled(!canZoom)

            Divider()

            Toggle(
                "SelectionInspector",
                isOn: isInspectorPresented ?? .constant(false)
            )
            .keyboardShortcut("i", modifiers: .command)
            .disabled(isInspectorPresented == nil)
        }
    }

    private func diagramViewStateBinding(
        _ keyPath: ReferenceWritableKeyPath<DiagramViewState, Bool>
    ) -> Binding<Bool> {
        .init(
            get: { diagramViewState?[keyPath: keyPath] ?? false },
            set: { diagramViewState?[keyPath: keyPath] = $0 }
        )
    }
}

extension FocusedValues {
    @Entry var editorLayout: Binding<EditorLayout>?
    @Entry var timetableDirection: Binding<TrainDirection>?
    @Entry var isInspectorPresented: Binding<Bool>?
}
