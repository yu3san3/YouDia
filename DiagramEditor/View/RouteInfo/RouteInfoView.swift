import DiagramCore
import SwiftUI

struct RouteInfoView: View {
    let route: Route

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager

    @State private var commentDraft = ""
    @FocusState private var isCommentFocused: Bool

    private var defaultStationSpacingMinutes: Binding<Int> {
        .init(
            get: { route.defaultStationSpacing.minutes },
            set: { minutes in
                document.editRoute(
                    actionName: "EditDefaultStationSpacing",
                    undoManager: undoManager
                ) { route in
                    route.defaultStationSpacing = .init(minutes: minutes)
                }
            }
        )
    }

    var body: some View {
        Form {
            Section {
                CommittingTextField(title: "RouteName", text: route.name) { newName in
                    document.editRoute(
                        actionName: "EditRouteName",
                        undoManager: undoManager
                    ) {
                        $0.name = newName
                    }
                }

                CommittingTextField(
                    title: "DiagramStartTime",
                    text: route.diagramStartTime.timetableText
                ) { text in
                    try? document.editRoute(
                        actionName: "EditDiagramStartTime",
                        undoManager: undoManager
                    ) { route in
                        route.diagramStartTime = try TrainTime(timetableText: text)
                    }
                }

                VStack(alignment: .leading) {
                    Stepper(
                        value: defaultStationSpacingMinutes,
                        in: DefaultStationSpacing.minutesRange
                    ) {
                        LabeledContent("DefaultStationSpacing") {
                            Text("Minutes \(route.defaultStationSpacing.minutes)")
                                .monospacedDigit()
                        }
                    }

                    Text("DefaultStationSpacingDescription")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Comment") {
                TextEditor(text: $commentDraft)
                    .font(.body)
                    .frame(minHeight: 200)
                    .focused($isCommentFocused)
                    .focusedValue(\.isEditingText, isCommentFocused)
                    .onChange(of: isCommentFocused) {
                        if !isCommentFocused {
                            commitComment()
                        }
                    }
            }
        }
        .formStyle(.grouped)
        .disabled(!isDocumentEditable)
        .onAppear {
            commentDraft = route.comment
        }
        .onChange(of: route.comment) {
            if !isCommentFocused {
                commentDraft = route.comment
            }
        }
        .onDisappear(perform: commitComment)
    }

    private func commitComment() {
        guard commentDraft != route.comment else { return }

        let comment = commentDraft
        document.editRoute(
            actionName: "EditComment",
            undoManager: undoManager
        ) {
            $0.comment = comment
        }
    }
}

#Preview {
    RouteInfoView(route: .sample)
        .frame(width: 500, height: 500)
}
