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

    @Environment(\.isDocumentEditable) private var isDocumentEditable

    @State private var grid: TimetableGrid?
    @State private var editingCell: EditingCell?
    @State private var revealRequest: CanvasRevealRequest?
    @State private var needsReveal = false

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
            copy: actions.copySelectedTrains,
            cut: actions.cutSelectedTrains,
            paste: actions.pasteTrains
        )
    }

    var body: some View {
        ZStack {
            if let grid {
                let content = TimetableCanvasContent(
                    grid: grid,
                    selectedTrainIDs: selection.trainIDs,
                    focusedCell: selection.focusedCell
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
                    onKeyPress: { keyPress in
                        handle(
                            keyPress,
                            grid: grid
                        )
                    },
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
        guard case let .click(location, modifiers, clickCount) = event else { return }

        switch location.region {
        case .body:
            let cell = content.cell(at: location.point)
            guard let cell else { return }

            if !modifiers.isDisjoint(with: [.command, .shift]) {
                selection.toggleTrain(cell.trainID)
            } else {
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

            if !modifiers.isDisjoint(with: [.command, .shift]) {
                selection.toggleTrain(trainID)
            } else {
                selection.selectTrain(trainID)
                if clickCount >= 2 {
                    onOpenTrainProperties?()
                }
            }
        case .corner, .rowHeader:
            selection.selectTrains([])
        }
    }

    private func handle(
        _ keyPress: CanvasKeyPress,
        grid: TimetableGrid
    ) -> KeyPress.Result {
        guard let focusedCell = selection.focusedCell else {
            let isFocusStartKey = keyPress.key == .rightArrow || keyPress.key == .downArrow
            guard
                isFocusStartKey,
                let firstTrainID = grid.trainColumns.first?.trainID,
                let firstCell = grid.firstCell(of: firstTrainID)
            else { return .ignored }

            selection.focus(firstCell)
            return .handled
        }

        let move: TimetableGrid.CellMove?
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

            actions.clearFocusedTime()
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

        guard
            let move,
            let movedCell = grid.cell(movedFrom: focusedCell, by: move)
        else { return .handled }

        selection.focus(movedCell)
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
                #if os(macOS)
                    NSSound.beep()
                #endif
                return
            }
        }

        let gridMove: TimetableGrid.CellMove? =
            switch move {
            case .nextRow: .down
            case .nextColumn: .right
            case .previousColumn: .left
            case .none: nil
            }
        let movedCell = gridMove.flatMap { grid?.cell(movedFrom: cell, by: $0) }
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
        let selectedColumnRect = leftmostSelectedTrainID.flatMap(content.columnRect)
        let target: (rect: CGRect, placement: CanvasRevealRequest.Placement)? =
            focusedRect.map { ($0, .nearestEdge) } ?? selectedColumnRect.map { ($0, .leadingEdge) }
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
