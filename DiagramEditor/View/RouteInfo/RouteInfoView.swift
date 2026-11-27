import DiagramCore
import SwiftUI

struct RouteInfoView: View {
    let route: Route

    @Environment(\.document) private var document
    @Environment(\.isDocumentEditable) private var isDocumentEditable
    @Environment(\.undoManager) private var undoManager

    @State private var commentDraft = ""
    @FocusState private var isCommentFocused: Bool

    var body: some View {
        Form {
            Section {
                CommittingTextField(title: "RouteName", text: route.name) { newName in
                    document.edit("EditRouteName", undoManager: undoManager) { $0.name = newName }
                }

                CommittingTextField(
                    title: "DiagramStartTime",
                    text: route.diagramStartTime.timetableText
                ) { text in
                    try? document.edit("EditDiagramStartTime", undoManager: undoManager) { route in
                        route.diagramStartTime = try TrainTime(timetableText: text)
                    }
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
        document.edit("EditComment", undoManager: undoManager) { $0.comment = comment }
    }
}

#Preview {
    RouteInfoView(route: .sample)
        .frame(width: 500, height: 500)
}
