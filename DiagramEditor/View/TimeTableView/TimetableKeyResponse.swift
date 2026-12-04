/// 時刻表のキャンバスで押したキーに、選択と編集をどう応じるか。
enum TimetableKeyResponse: Equatable {
    case focus(TimetableCell)
    case extendCellRange(to: TimetableCell)
    /// `initialText` が `nil` なら、セルの今の時刻を入力欄に出す。
    case beginEditing(
        TimetableCell,
        initialText: String?
    )
    case clearFocus
    case clearSelectedTimes
    case consumeWithoutChange
    case passThrough

    init(
        _ keyPress: CanvasKeyPress,
        focusedCell: TimetableCell?,
        cellOrder: TimetableCellOrder
    ) {
        guard let focusedCell else {
            let isFocusStartKey = keyPress.key == .rightArrow || keyPress.key == .downArrow
            let firstCell = cellOrder.trainIDs.first.flatMap(cellOrder.firstCell)
            guard
                isFocusStartKey,
                let firstCell
            else {
                self = .passThrough
                return
            }

            self = .focus(firstCell)
            return
        }

        let move: TimetableCellOrder.CellMove
        switch keyPress.key {
        case .upArrow: move = .up
        case .downArrow: move = .down
        case .leftArrow: move = .left
        case .rightArrow: move = .right
        case .tab: move = keyPress.modifiers.contains(.shift) ? .left : .right
        case .returnKey:
            self = .beginEditing(
                focusedCell,
                initialText: nil
            )
            return

        case .escape:
            self = .clearFocus
            return

        case .delete:
            self = .clearSelectedTimes
            return

        case let .character(character):
            let isTimeCharacter =
                character.isASCII
                && (character.isNumber
                    || character == ":")
            let shortcutModifiers: CanvasModifiers = [.command, .control, .option]
            let hasShortcutModifier = !keyPress.modifiers.isDisjoint(with: shortcutModifiers)
            guard
                isTimeCharacter,
                !hasShortcutModifier
            else {
                self = .passThrough
                return
            }

            self = .beginEditing(
                focusedCell,
                initialText: String(character)
            )
            return
        }

        let movedCell = cellOrder.cell(
            movedFrom: focusedCell,
            by: move
        )
        guard let movedCell else {
            self = .consumeWithoutChange
            return
        }

        let extendsCellRange = keyPress.modifiers.contains(.shift) && keyPress.key != .tab
        self = extendsCellRange ? .extendCellRange(to: movedCell) : .focus(movedCell)
    }
}
