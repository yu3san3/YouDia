//
//  TimeTableView.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2023/11/10.
//

import DiagramCore
import SwiftUI

struct TimeTableView: View {
    private enum Const {
        static let trainReorderAutoscrollEdgeWidth: CGFloat = 24
        /// 端の列や行で選択を止められるよう、セルの幅と行の高さより十分狭くする。
        static let cellSelectionAutoscrollEdgeWidth: CGFloat = 4
    }

    let route: Route
    let timetableID: Timetable.ID
    let direction: TrainDirection
    let selection: EditorSelection
    let actions: TimetableEditingActions?
    let scrollPosition: CanvasScrollPosition
    var onOpenSelectionInspector: (() -> Void)?
    var onEditTrainRemark: (() -> Void)?

    @Environment(\.isDocumentEditable) private var isDocumentEditable

    @State private var grid: TimetableGrid?
    @State private var editingCell: EditingCell?
    @State private var revealRequest: CanvasRevealRequest?
    @State private var needsReveal = false
    @State private var drag: TimetableDrag?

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

    /// 列車の並べ替えは列見出しから始めるため、縦にスクロールすると表が勝手に動く。
    private var autoscroll: CanvasAutoscroll? {
        switch drag {
        case .reorderingTrains:
            .init(
                axes: .horizontal,
                edgeWidth: Const.trainReorderAutoscrollEdgeWidth
            )

        case .selectingCells:
            .init(
                axes: [.horizontal, .vertical],
                edgeWidth: Const.cellSelectionAutoscrollEdgeWidth
            )

        case nil:
            nil
        }
    }

    private var cursor: CanvasCursor {
        switch drag {
        case .reorderingTrains: .closedHand
        case .selectingCells, nil: .arrow
        }
    }

    var body: some View {
        ZStack {
            if let grid {
                let content = TimetableCanvasContent(
                    grid: grid,
                    selectedTrainIDs: selection.trainIDs,
                    selectedCellRange: selection.cellRange,
                    focusedCell: selection.focusedCell,
                    trainDropIndex: drag?.trainDropIndex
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
                    autoscroll: autoscroll,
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
                    cursor: cursor,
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
            guard drag != .selectingCells else { return }

            reveal(content: grid.map { TimetableCanvasContent(grid: $0) })
        }
        .onChange(of: selection.trainIDs) {
            guard drag != .selectingCells else { return }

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
            let clickedCell = bodyCell(
                at: location,
                content: content
            )
            if let clickedCell,
                let actions
            {
                let isInHandlingTarget = actions.handlingTargetContains(clickedCell)
                let isSelectedTrainWithoutFocus =
                    !actions.hasFocusedCell
                    && selection.trainIDs.contains(clickedCell.trainID)
                let keepsSelection = isInHandlingTarget || isSelectedTrainWithoutFocus
                if !keepsSelection {
                    selection.focus(clickedCell)
                }
                return
            }

            let trainID = trainID(
                at: location,
                content: content
            )
            guard let trainID else { return }

            if !selection.trainIDs.contains(trainID) {
                selection.selectTrain(trainID)
            }

        case let .dragBegan(location, modifiers):
            beginDrag(
                at: location,
                selectionMode: .init(modifiers),
                content: content
            )

        case let .dragChanged(_, bodyPoint):
            switch drag {
            case .reorderingTrains:
                let dropIndex = content.trainDropIndex(atX: bodyPoint.x)
                if drag?.trainDropIndex != dropIndex {
                    drag = .reorderingTrains(dropIndex: dropIndex)
                }

            case .selectingCells:
                extendCellRange(
                    to: bodyPoint,
                    content: content
                )

            case nil:
                break
            }

        case let .dragEnded(_, bodyPoint):
            let endedDrag = drag
            drag = nil
            switch endedDrag {
            case .reorderingTrains:
                let dropIndex = content.trainDropIndex(atX: bodyPoint.x)
                actions?.moveSelectedTrains(toOffset: dropIndex)

            case .selectingCells:
                extendCellRange(
                    to: bodyPoint,
                    content: content
                )
                reveal(content: content)

            case nil:
                break
            }

        case .dragCancelled:
            drag = nil
        }
    }

    private func beginDrag(
        at location: CanvasLocation,
        selectionMode: ClickSelectionMode,
        content: TimetableCanvasContent
    ) {
        let draggedTrainID = draggableTrainID(
            at: location,
            content: content
        )
        if let draggedTrainID {
            if !selection.trainIDs.contains(draggedTrainID) {
                handleTrainClick(
                    draggedTrainID,
                    selectionMode: selectionMode,
                    grid: content.grid,
                    onDoubleClick: nil
                )
            }
            drag = .reorderingTrains(dropIndex: content.trainDropIndex(atX: location.point.x))
            return
        }

        switch selectionMode {
        case .toggle:
            // ⌘ + クリックが少し動いてドラッグになっても、クリックと同じく列車の選択を切り替える。
            let toggledTrainID = trainID(
                at: location,
                content: content
            )
            if let toggledTrainID {
                selection.toggleTrain(toggledTrainID)
            }

        case .extend, .replace:
            let cell = location.region == .body ? content.cell(at: location.point) : nil
            let isEditing = editingCell != nil
            guard
                let cell,
                !isEditing
            else { return }

            if selectionMode == .extend {
                selection.extendCellRange(
                    to: cell,
                    in: content.grid.cellOrder
                )
            } else {
                selection.focus(cell)
            }
            drag = .selectingCells
        }
    }

    private func extendCellRange(
        to bodyPoint: CGPoint,
        content: TimetableCanvasContent
    ) {
        let cell = content.nearestCell(to: bodyPoint)
        let isFocusedCell = cell == selection.focusedCell
        guard
            let cell,
            !isFocusedCell
        else { return }

        selection.extendCellRange(
            to: cell,
            in: content.grid.cellOrder
        )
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
                onDoubleClick: clickCount >= 2 ? onOpenSelectionInspector : nil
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

        let trainItems: [CanvasMenuItem] = [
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

        let showsHandlingItems =
            bodyCell(
                at: location,
                content: content
            ) != nil
        let handlingSummary = actions.handlingSummary
        guard
            showsHandlingItems,
            let handlingSummary
        else { return trainItems }

        let handlingItems: [CanvasMenuItem] = StationHandling.displayOrder.map { handling in
            let coverage = handlingSummary.coverage(of: handling)
            let checkState: CanvasMenuItem.CheckState =
                switch coverage {
                case .everyTarget: .on
                case .someTargets: .mixed
                case .noTarget: .off
                }
            return .action(
                title: String(localized: handling.title),
                checkState: checkState,
                perform: { actions.setHandling(handling) }
            )
        }
        return handlingItems + [.separator] + trainItems
    }

    private func bodyCell(
        at location: CanvasLocation,
        content: TimetableCanvasContent
    ) -> TimetableCell? {
        guard location.region == .body else { return nil }

        return content.cell(at: location.point)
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

private enum TimetableDrag: Equatable {
    case reorderingTrains(dropIndex: Int)
    case selectingCells

    var trainDropIndex: Int? {
        switch self {
        case let .reorderingTrains(dropIndex): dropIndex
        case .selectingCells: nil
        }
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
