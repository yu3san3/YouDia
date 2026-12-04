import SwiftUI

/// Undo を 1 文字ずつ積まないため、入力中は値を書き換えない。
struct CommittingTextField: View {
    let title: LocalizedStringKey
    let text: String
    var prompt: Text?
    var axis: Axis = .horizontal
    var isFocusRequested: Binding<Bool> = .constant(false)
    let onCommit: (String) -> Void

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(
            title,
            text: $draft,
            prompt: prompt,
            axis: axis
        )
        .focused($isFocused)
        .focusedValue(\.isEditingText, isFocused)
        .onAppear {
            draft = text
        }
        .onChange(of: text) { oldText, newText in
            let hasUncommittedEdit = isFocused && draft != oldText
            if !hasUncommittedEdit {
                draft = newText
            }
        }
        .onChange(of: isFocused) {
            if !isFocused {
                commit()
            }
        }
        .onSubmit(commit)
        .onDisappear(perform: commit)
        .task(id: isFocusRequested.wrappedValue) {
            guard isFocusRequested.wrappedValue else { return }

            isFocused = true
            isFocusRequested.wrappedValue = false
        }
    }

    private func commit() {
        guard draft != text else { return }

        onCommit(draft)
        // 確定に失敗して text が変わらなくても、フォーカスが外れたときに同じ入力をもう一度確定しないよう、draft を text に戻す。
        // 確定に成功したときは、onChange(of: text) が draft を新しい値にする。
        draft = text
    }
}

#Preview {
    CommittingTextField(title: "Name", text: "名鉄名古屋本線") { _ in }
        .padding()
}
