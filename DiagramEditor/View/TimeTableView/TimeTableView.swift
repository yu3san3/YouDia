//
//  TimeTableView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2023/11/10.
//

import DiagramCore
import SwiftUI

struct TimeTableView: View {
    let route: Route
    let timetableID: Timetable.ID
    let direction: TrainDirection
    let selection: EditorSelection
    let actions: TimetableEditingActions?
    let scrollPosition: CanvasScrollPosition
    var onOpenTrainProperties: (() -> Void)?
    var onEditTrainRemark: (() -> Void)?

    @Environment(\.isDocumentEditable) private var isDocumentEditable

    @State private var grid: TimetableGrid?
    @State private var editingCell: EditingCell?
    @State private var revealRequest: CanvasRevealRequest?
    @State private var needsReveal = false
    @State private var trainDropIndex: Int?

    private var gridInput: TimetableGrid.Input {
        .init(
            stations: route.stations,
            trains: route.timetable(with: timetableID)?.trains(for: direction) ?? [],
            trainTypes: route.trainTypes,
            direction: direction
        )
    }

    private var pasteboardActions: CanvasPasteboardActions? {
        guard let actions else { return nil }

        return .init(
            canCopy: actions.hasSelectedTrains,
            canCut: actions.hasSelectedTrains,
            canPaste: actions.canPaste,
            copy: actions.copy,
            cut: actions.cut,
            paste: actions.paste
        )
    }

    var body: some View {
        ZStack {
            if let grid {
                let content = TimetableCanvasContent(
                    grid: grid,
                    selectedTrainIDs: selection.trainIDs,
                    selectedCellRange: selection.cellRange,
                    focusedCell: selection.focusedCell,
                    trainDropIndex: trainDropIndex
                )

                FrozenHeaderCanvas(
                    content: content,
                    scrollPosition: scrollPosition,
                    onPointerEvent: { event in
                        handle(
                            event,
                            content: content
                        )
                    },
                    autoscrollsWhileDragging: trainDropIndex != nil,
                    onKeyPress: { keyPress in
                        handle(
                            keyPress,
                            grid: grid
                        )
                    },
                    makeContextMenuItems: { location in
                        contextMenuItems(
                            at: location,
                            content: content
                        )
                    },
                    cursor: trainDropIndex == nil ? .arrow : .closedHand,
                    editingField: editingField(content: content),
                    revealRequest: revealRequest,
                    pasteboardActions: pasteboardActions
                )
            } else {
                ProgressView()
            }
        }
        .focusedValue(\.isEditingText, editingCell != nil)
        .task(id: gridInput) {
            let grid = await TimetableGrid.make(gridInput)
            guard !Task.isCancelled else { return }

            self.grid = grid
            if needsReveal {
                reveal(content: .init(grid: grid))
            }
        }
        .onChange(of: selection.focusedCell) {
            reveal(content: grid.map { TimetableCanvasContent(grid: $0) })
        }
        .onChange(of: selection.trainIDs) {
            reveal(content: grid.map { TimetableCanvasContent(grid: $0) })
        }
    }

    private func editingField(content: TimetableCanvasContent) -> CanvasEditingField? {
        guard
            let editingCell,
            let bodyRect = content.rect(of: editingCell.cell)
        else { return nil }

        return .init(
            id: editingCell,
            bodyRect: bodyRect,
            initialText: editingCell.initialText,
            onCommit: { text, move in
                commitEditing(
                    text,
                    initialText: editingCell.initialText,
                    at: editingCell.cell,
                    move: move
                )
            },
            onCancel: {
                self.editingCell = nil
            }
        )
    }

    private func handle(
        _ event: CanvasPointerEvent,
        content: TimetableCanvasContent
    ) {
        switch event {
        case let .click(location, modifiers, clickCount):
            handleClick(
                at: location,
                modifiers: modifiers,
                clickCount: clickCount,
                content: content
            )
        case let .secondaryClick(location):
            let trainID = trainID(
                at: location,
                content: content
            )
            guard let trainID else { return }

            if !selection.trainIDs.contains(trainID) {
                selection.selectTrain(trainID)
            }
        case let .dragBegan(location, modifiers):
            let trainID = draggableTrainID(
                at: location,
                content: content
            )
            guard let trainID else { return }

            if !selection.trainIDs.contains(trainID) {
                handleTrainClick(
                    trainID,
                    selectionMode: .init(modifiers),
                    grid: content.grid,
                    onDoubleClick: nil
                )
            }
            trainDropIndex = content.trainDropIndex(atX: location.point.x)
        case let .dragChanged(_, bodyPoint):
            guard trainDropIndex != nil else { return }

            let dropIndex = content.trainDropIndex(atX: bodyPoint.x)
            if trainDropIndex != dropIndex {
                trainDropIndex = dropIndex
            }
        case let .dragEnded(_, bodyPoint):
            guard trainDropIndex != nil else { return }

            trainDropIndex = nil
            let dropIndex = content.trainDropIndex(atX: bodyPoint.x)
            actions?.moveSelectedTrains(toOffset: dropIndex)
        case .dragCancelled:
            trainDropIndex = nil
        }
    }

    private func draggableTrainID(
        at location: CanvasLocation,
        content: TimetableCanvasContent
    ) -> Train.ID? {
        let canEditTrainOrder =
            isDocumentEditable
            && actions != nil
            && editingCell == nil
        let isOnColumnHeader = location.region == .columnHeader
        guard
            canEditTrainOrder,
            isOnColumnHeader
        else { return nil }

        return content.trainID(atX: location.point.x)
    }

    private func handleClick(
        at location: CanvasLocation,
        modifiers: CanvasModifiers,
        clickCount: Int,
        content: TimetableCanvasContent
    ) {
        let selectionMode = ClickSelectionMode(modifiers)
        switch location.region {
        case .body:
            let remarkTrainID = content.trainID(inRemarkAt: location.point)
            if let remarkTrainID {
                handleTrainClick(
                    remarkTrainID,
                    selectionMode: selectionMode,
                    grid: content.grid,
                    onDoubleClick: clickCount >= 2 ? onEditTrainRemark : nil
                )
                return
            }

            let cell = content.cell(at: location.point)
            guard let cell else { return }

            switch selectionMode {
            case .extend:
                selection.extendCellRange(
                    to: cell,
                    in: content.grid.cellOrder
                )
            case .toggle:
                selection.toggleTrain(cell.trainID)
            case .replace:
                selection.focus(cell)
                if clickCount >= 2 {
                    beginEditing(cell)
                }
            }
        case .columnHeader:
            let trainID = content.trainID(atX: location.point.x)
            guard let trainID else {
                selection.selectTrains([])
                return
            }

            handleTrainClick(
                trainID,
                selectionMode: selectionMode,
                grid: content.grid,
                onDoubleClick: clickCount >= 2 ? onOpenTrainProperties : nil
            )
        case .corner, .rowHeader:
            selection.selectTrains([])
        }
    }

    private func handleTrainClick(
        _ trainID: Train.ID,
        selectionMode: ClickSelectionMode,
        grid: TimetableGrid,
        onDoubleClick: (() -> Void)?
    ) {
        switch selectionMode {
        case .extend:
            extendTrainSelection(
                to: trainID,
                grid: grid
            )
        case .toggle:
            selection.toggleTrain(trainID)
        case .replace:
            selection.selectTrain(trainID)
            onDoubleClick?()
        }
    }

    private func extendTrainSelection(
        to trainID: Train.ID,
        grid: TimetableGrid
    ) {
        selection.extendTrainSelection(
            to: trainID,
            in: grid.cellOrder.trainIDs
        )
    }

    private func trainID(
        at location: CanvasLocation,
        content: TimetableCanvasContent
    ) -> Train.ID? {
        switch location.region {
        case .body:
            content.cell(at: location.point)?.trainID
                ?? content.trainID(inRemarkAt: location.point)
        case .columnHeader: content.trainID(atX: location.point.x)
        case .corner, .rowHeader: nil
        }
    }

    private func contextMenuItems(
        at location: CanvasLocation,
        content: TimetableCanvasContent
    ) -> [CanvasMenuItem] {
        guard
            isDocumentEditable,
            let actions
        else { return [] }

        let trainID = trainID(
            at: location,
            content: content
        )
        guard let trainID else {
            return [
                .action(
                    title: String(localized: "InsertTrain"),
                    perform: { actions.insertNewTrain(.end) }
                )
            ]
        }

        return [
            .action(
                title: String(localized: "InsertTrainBefore"),
                perform: { actions.insertNewTrain(.before(trainID)) }
            ),
            .action(
                title: String(localized: "InsertTrainAfter"),
                perform: { actions.insertNewTrain(.after(trainID)) }
            ),
            .separator,
            .action(
                title: String(localized: "DuplicateTrains"),
                perform: actions.duplicateSelectedTrains
            ),
            .action(
                title: String(localized: "DeleteTrains"),
                perform: actions.removeSelectedTrains
            ),
        ]
    }

    private func handle(
        _ keyPress: CanvasKeyPress,
        grid: TimetableGrid
    ) -> KeyPress.Result {
        guard let focusedCell = selection.focusedCell else {
            let isFocusStartKey = keyPress.key == .rightArrow || keyPress.key == .downArrow
            let firstCell = grid.cellOrder.trainIDs.first.flatMap(grid.cellOrder.firstCell)
            guard
                isFocusStartKey,
                let firstCell
            else { return .ignored }

            selection.focus(firstCell)
            return .handled
        }

        let move: TimetableCellOrder.CellMove?
        switch keyPress.key {
        case .upArrow: move = .up
        case .downArrow: move = .down
        case .leftArrow: move = .left
        case .rightArrow: move = .right
        case .tab: move = keyPress.modifiers.contains(.shift) ? .left : .right
        case .returnKey:
            beginEditing(focusedCell)
            return .handled
        case .escape:
            selection.focus(nil)
            return .handled
        case .delete:
            guard let actions else { return .ignored }

            actions.clearSelectedTimes()
            return .handled
        case let .character(character):
            let isTimeCharacter =
                character.isASCII
                && (character.isNumber
                    || character == ":")
            guard
                isTimeCharacter,
                keyPress.modifiers.isDisjoint(with: [.command, .control, .option])
            else { return .ignored }

            beginEditing(
                focusedCell,
                initialText: String(character)
            )
            return .handled
        }

        let movedCell = move.flatMap { move in
            grid.cellOrder.cell(
                movedFrom: focusedCell,
                by: move
            )
        }
        guard let movedCell else { return .handled }

        let extendsCellRange = keyPress.modifiers.contains(.shift) && keyPress.key != .tab
        if extendsCellRange {
            selection.extendCellRange(
                to: movedCell,
                in: grid.cellOrder
            )
        } else {
            selection.focus(movedCell)
        }
        return .handled
    }

    /// `initialText` が `nil` なら、セルの今の時刻を入力欄に出す。
    private func beginEditing(
        _ cell: TimetableCell,
        initialText: String? = nil
    ) {
        guard isDocumentEditable else { return }

        let currentTime = route.timetable(with: timetableID)?
            .train(with: cell.trainID)?
            .stationTimes[cell.stationID]?
            .time(of: cell.kind)
        editingCell = .init(
            cell: cell,
            initialText: initialText ?? currentTime?.timetableText ?? ""
        )
    }

    private func commitEditing(
        _ text: String,
        initialText: String,
        at cell: TimetableCell,
        move: CanvasEditingField.CommitMove
    ) {
        editingCell = nil
        if text != initialText {
            do {
                try actions?.enterTime(
                    text,
                    at: cell
                )
            } catch {
                return
            }
        }

        let gridMove: TimetableCellOrder.CellMove? =
            switch move {
            case .nextRow: .down
            case .nextColumn: .right
            case .previousColumn: .left
            case .none: nil
            }
        let movedCell = gridMove.flatMap { move in
            grid?.cellOrder.cell(
                movedFrom: cell,
                by: move
            )
        }
        if let movedCell {
            selection.focus(movedCell)
        }
    }

    private func reveal(content: TimetableCanvasContent?) {
        guard let content else {
            needsReveal = true
            return
        }

        let focusedRect = selection.focusedCell.flatMap(content.rect)
        let leftmostSelectedTrainID = content.grid.trainColumns
            .map(\.trainID)
            .first { selection.trainIDs.contains($0) }
        let leadColumnRect = selection.leadTrainID.flatMap(content.columnRect)
        let revealedColumnRect =
            leadColumnRect ?? leftmostSelectedTrainID.flatMap(content.columnRect)
        let target: (rect: CGRect, placement: CanvasRevealRequest.Placement)? =
            focusedRect.map { ($0, .nearestEdge) } ?? revealedColumnRect.map { ($0, .leadingEdge) }
        guard let target else {
            needsReveal = true
            return
        }

        needsReveal = false
        revealRequest = .init(
            id: (revealRequest?.id ?? 0) + 1,
            bodyRect: target.rect,
            placement: target.placement
        )
    }
}

private enum ClickSelectionMode {
    case extend
    case toggle
    case replace

    init(_ modifiers: CanvasModifiers) {
        if modifiers.contains(.shift) {
            self = .extend
        } else if modifiers.contains(.command) {
            self = .toggle
        } else {
            self = .replace
        }
    }
}

private struct EditingCell: Hashable {
    let cell: TimetableCell
    let initialText: String
}

#Preview {
    TimeTableView(
        route: .sample,
        timetableID: Route.sample.timetables[0].id,
        direction: .down,
        selection: .init(),
        actions: nil,
        scrollPosition: .init()
    )
}
