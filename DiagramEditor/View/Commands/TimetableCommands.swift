import DiagramCore
import SwiftUI

struct TimetableCommands: Commands {
    @FocusedValue(\.timetableEditingActions) private var actions
    @FocusedValue(\.isEditingText) private var isEditingText

    private var canEditCell: Bool { actions?.hasFocusedCell ?? false }

    private var canEditTrains: Bool { actions?.hasSelectedTrains ?? false }

    /// メニューのショートカットは入力欄より先にキーを受け取るため、文字の編集と重なるショートカットは入力中に止める。
    private var canUseTextEditingKeys: Bool { !(isEditingText ?? false) }

    var body: some Commands {
        CommandMenu("TimetableMenu") {
            Button("InsertTrain") {
                actions?.insertNewTrain()
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])
            .disabled(actions == nil)

            Button("DuplicateTrains") {
                actions?.duplicateSelectedTrains()
            }
            .keyboardShortcut("d", modifiers: .command)
            .disabled(!canEditTrains)

            Button("DeleteTrains") {
                actions?.removeSelectedTrains()
            }
            .keyboardShortcut(.delete, modifiers: .command)
            .disabled(!canEditTrains || !canUseTextEditingKeys)

            Divider()

            Button("ShiftLaterTimesForward") {
                actions?.shiftTimes(by: 1, scope: .focusedTimeAndLater)
            }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(!canEditCell)

            Button("ShiftLaterTimesBackward") {
                actions?.shiftTimes(by: -1, scope: .focusedTimeAndLater)
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(!canEditCell)

            Button("ShiftStationTimeForward") {
                actions?.shiftTimes(by: 1, scope: .focusedTimeAndLaterInStation)
            }
            .keyboardShortcut("]", modifiers: [.command, .option])
            .disabled(!canEditCell)

            Button("ShiftStationTimeBackward") {
                actions?.shiftTimes(by: -1, scope: .focusedTimeAndLaterInStation)
            }
            .keyboardShortcut("[", modifiers: [.command, .option])
            .disabled(!canEditCell)

            Divider()

            Button(StationHandling.stop.title) {
                actions?.setHandling(.stop)
            }
            .disabled(!canEditCell)

            Button(StationHandling.pass.title) {
                actions?.setHandling(.pass)
            }
            .keyboardShortcut("-", modifiers: .command)
            .disabled(!canEditCell || !canUseTextEditingKeys)

            Button("TogglePassAndStop") {
                actions?.togglePassAndStop()
            }
            .keyboardShortcut("-", modifiers: .option)
            .disabled(!canEditCell || !canUseTextEditingKeys)

            Button(StationHandling.notGoThrough.title) {
                actions?.setHandling(.notGoThrough)
            }
            .keyboardShortcut("-", modifiers: [.command, .shift])
            .disabled(!canEditCell || !canUseTextEditingKeys)

            Button(StationHandling.notOperated.title) {
                actions?.setHandling(.notOperated)
            }
            .disabled(!canEditCell)

            Divider()

            Button("StartAtThisStation") {
                actions?.setOriginAtFocusedStation()
            }
            .keyboardShortcut("u", modifiers: [.command, .control])
            .disabled(!canEditCell)

            Button("TerminateAtThisStation") {
                actions?.setTerminalAtFocusedStation()
            }
            .keyboardShortcut("i", modifiers: [.command, .control])
            .disabled(!canEditCell)

            Button("InsertStationTime") {
                actions?.insertStationTime()
            }
            .disabled(!canEditCell)

            Button("DeleteStationTime") {
                actions?.deleteStationTime()
            }
            .disabled(!canEditCell)

            Button("CopyTimeFromStation") {
                actions?.onRequestStationTimeCopy?()
            }
            .keyboardShortcut("t", modifiers: [.command, .option])
            .disabled(!canEditCell)

            Divider()

            Button("JoinTrains") {
                actions?.joinFocusedTrain()
            }
            .keyboardShortcut("j", modifiers: [.command, .option])
            .disabled(!canEditCell)

            Button("SplitTrain") {
                actions?.splitFocusedTrain()
            }
            .disabled(!canEditCell)

            Divider()

            Button("SortTrainsByHandling") {
                actions?.sortTrainsByHandling()
            }
            .disabled(!canEditCell)

            Button("SortTrainsByTrainType") {
                actions?.sortTrainsByTrainType()
            }
            .disabled(actions == nil)
        }
    }
}

extension FocusedValues {
    @Entry var isEditingText: Bool?
}
