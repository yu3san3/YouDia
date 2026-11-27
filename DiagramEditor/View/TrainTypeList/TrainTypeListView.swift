import DiagramCore
import SwiftUI

struct TrainTypeListView: View {
    let trainTypes: [TrainType]

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager
    @Environment(\.self) private var environment

    @State private var selection: Set<TrainType.ID> = []
    @State private var editingError: RouteEditingError?

    var body: some View {
        Table(trainTypes, selection: $selection) {
            TableColumn("TrainTypeName") { trainType in
                CommittingTextField(
                    title: "TrainTypeName",
                    text: trainType.name
                ) { newName in
                    updateTrainType(
                        trainType.id,
                        "EditTrainTypeName"
                    ) { $0.name = newName }
                }
                .labelsHidden()
            }
            .width(min: 120, ideal: 160)

            TableColumn("ShortName") { trainType in
                CommittingTextField(
                    title: "ShortName",
                    text: trainType.shortName
                ) { newName in
                    updateTrainType(
                        trainType.id,
                        "EditShortName"
                    ) { $0.shortName = newName }
                }
                .labelsHidden()
            }
            .width(min: 60, ideal: 80)

            TableColumn("TimetableTextColor") { trainType in
                ColorPicker(
                    "TimetableTextColor",
                    selection: colorBinding(
                        trainType,
                        \.timetableTextColor
                    ),
                    supportsOpacity: false
                )
                .labelsHidden()
            }
            .width(70)

            TableColumn("DiagramLineColor") { trainType in
                ColorPicker(
                    "DiagramLineColor",
                    selection: colorBinding(
                        trainType,
                        \.diagramLineColor
                    ),
                    supportsOpacity: false
                )
                .labelsHidden()
            }
            .width(70)

            TableColumn("DiagramLineStyle") { trainType in
                Picker(
                    "DiagramLineStyle",
                    selection: binding(
                        trainType,
                        \.diagramLineStyle,
                        "ChangeLineStyle"
                    )
                ) {
                    ForEach(TrainType.LineStyle.allCases, id: \.self) { lineStyle in
                        HStack {
                            Text(lineStyle.localizedName)

                            LineStyleSample(lineStyle: lineStyle)
                        }
                    }
                }
                .labelsHidden()
            }
            .width(min: 110, ideal: 130)

            TableColumn("BoldLine") { trainType in
                Toggle(
                    "BoldLine",
                    isOn: binding(
                        trainType,
                        \.isDiagramLineBold,
                        "ChangeBoldLine"
                    )
                )
                .labelsHidden()
            }
            .width(50)

            TableColumn("StopMark") { trainType in
                Toggle(
                    "StopMark",
                    isOn: stopMarkBinding(trainType)
                )
                .labelsHidden()
            }
            .width(60)
        }
        .disabled(!isDocumentEditable)
        .toolbar {
            if isDocumentEditable {
                ToolbarItemGroup {
                    Button(action: appendTrainType) {
                        Label("AddTrainType", systemImage: "plus")
                    }

                    Button(action: duplicateSelectedTrainTypes) {
                        Label("DuplicateTrainType", systemImage: "plus.square.on.square")
                    }
                    .disabled(selection.isEmpty)

                    Button(action: removeSelectedTrainTypes) {
                        Label("DeleteTrainType", systemImage: "minus")
                    }
                    .disabled(selection.isEmpty)

                    Button {
                        moveSelectedTrainTypes(by: -1)
                    } label: {
                        Label("MoveUp", systemImage: "arrow.up")
                    }
                    .keyboardShortcut(.upArrow, modifiers: [.command, .option])
                    .disabled(selection.isEmpty)

                    Button {
                        moveSelectedTrainTypes(by: 1)
                    } label: {
                        Label("MoveDown", systemImage: "arrow.down")
                    }
                    .keyboardShortcut(.downArrow, modifiers: [.command, .option])
                    .disabled(selection.isEmpty)
                }
            }
        }
        .alert(
            "CannotDeleteTrainType",
            isPresented: .init(
                get: { editingError != nil },
                set: { if !$0 { editingError = nil } }
            ),
            presenting: editingError
        ) { _ in
            Button("OK") {}
        } message: { error in
            switch error {
            case .lastTrainType: Text("CannotDeleteLastTrainType")
            default: Text("CannotDeleteTrainTypeInUse")
            }
        }
    }

    private func binding<Value>(
        _ trainType: TrainType,
        _ keyPath: WritableKeyPath<TrainType, Value>,
        _ actionName: LocalizedStringResource
    ) -> Binding<Value> {
        .init(
            get: { trainType[keyPath: keyPath] },
            set: { newValue in
                updateTrainType(
                    trainType.id,
                    actionName
                ) { $0[keyPath: keyPath] = newValue }
            }
        )
    }

    private func colorBinding(
        _ trainType: TrainType,
        _ keyPath: WritableKeyPath<TrainType, DiagramCore.RGBColor>
    ) -> Binding<Color> {
        .init(
            get: { Color(trainType[keyPath: keyPath]) },
            set: { newColor in
                let rgbColor = DiagramCore.RGBColor(newColor.resolve(in: environment))
                updateTrainType(
                    trainType.id,
                    "ChangeColor"
                ) { $0[keyPath: keyPath] = rgbColor }
            }
        )
    }

    private func stopMarkBinding(_ trainType: TrainType) -> Binding<Bool> {
        .init(
            get: { trainType.stopMarkDrawing == .onStop },
            set: { isDrawn in
                updateTrainType(trainType.id, "ChangeStopMark") {
                    $0.stopMarkDrawing = isDrawn ? .onStop : .never
                }
            }
        )
    }

    private func updateTrainType(
        _ trainTypeID: TrainType.ID,
        _ actionName: LocalizedStringResource,
        _ body: @escaping (inout TrainType) -> Void
    ) {
        try? document.edit(
            actionName,
            undoManager: undoManager
        ) { route in
            try route.updateTrainType(trainTypeID, body)
        }
    }

    private func appendTrainType() {
        let trainType = TrainType(name: String(localized: "NewTrainType"))
        document.edit(
            "AddTrainType",
            undoManager: undoManager
        ) { route in
            route.appendTrainType(trainType)
        }
        selection = [trainType.id]
    }

    private func duplicateSelectedTrainTypes() {
        let trainTypeIDs = selection
        var duplicateIDs: Set<TrainType.ID> = []
        try? document.edit(
            "DuplicateTrainType",
            undoManager: undoManager
        ) { route in
            for trainTypeID in trainTypeIDs {
                duplicateIDs.insert(try route.duplicateTrainType(trainTypeID))
            }
        }
        selection = duplicateIDs
    }

    /// 使われている種別を含む場合は、どれも削除しない。
    private func removeSelectedTrainTypes() {
        let trainTypeIDs = selection
        do {
            try document.edit(
                "DeleteTrainType",
                undoManager: undoManager
            ) { route in
                for trainTypeID in trainTypeIDs {
                    try route.removeTrainType(trainTypeID)
                }
            }
            selection = []
        } catch {
            editingError = error as? RouteEditingError
        }
    }

    private func moveSelectedTrainTypes(by offset: Int) {
        let trainTypeIDs = selection
        document.edit(
            "MoveTrainType",
            undoManager: undoManager
        ) { route in
            route.moveTrainTypes(trainTypeIDs, by: offset)
        }
    }
}

extension TrainType.LineStyle {
    var localizedName: LocalizedStringKey {
        switch self {
        case .solid: "LineStyleSolid"
        case .dashed: "LineStyleDashed"
        case .dotted: "LineStyleDotted"
        case .dashDotted: "LineStyleDashDotted"
        }
    }
}

private struct LineStyleSample: View {
    private enum Const {
        static let width: CGFloat = 40
        static let height: CGFloat = 2
    }

    let lineStyle: TrainType.LineStyle

    var body: some View {
        Path { path in
            path.move(to: .init(x: 0, y: Const.height / 2))
            path.addLine(to: .init(x: Const.width, y: Const.height / 2))
        }
        .stroke(
            .primary,
            style: .init(
                lineWidth: Const.height,
                dash: lineStyle.dashPattern
            )
        )
        .frame(width: Const.width, height: Const.height)
    }
}

#Preview {
    TrainTypeListView(trainTypes: Route.sample.trainTypes)
        .frame(width: 700, height: 300)
}
