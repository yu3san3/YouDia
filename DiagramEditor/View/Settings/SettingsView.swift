import SwiftUI

struct SettingsView: View {
    @AppStorage(AppStorageKey.pasteShiftMinutes) private var pasteShiftMinutes = 0

    var body: some View {
        Form {
            Stepper(value: $pasteShiftMinutes, in: -720...720) {
                LabeledContent("PasteShiftMinutes") {
                    Text("Minutes \(pasteShiftMinutes)")
                        .monospacedDigit()
                }
            }

            Text("PasteShiftMinutesDescription")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .frame(width: 420)
    }
}

#Preview {
    SettingsView()
}
