import CoreGraphics
import DiagramCore
import SwiftUI

struct TimetableCanvasContent: FrozenHeaderCanvasContent {
    private enum Const {
        static let cellWidth: CGFloat = 44
        static let rowHeight: CGFloat = 20
        static let stationColumnWidth: CGFloat = 96
        static let trainNameHeight: CGFloat = 110
        static let remarkHeight: CGFloat = 200
        static let remarkMaxColumnCount = 2
        static let fontSize: CGFloat = 11
        static let textPadding: CGFloat = 3
        static let borderWidth: CGFloat = 0.5
        static let boundaryLineWidth: CGFloat = 1.5
        static let boundaryLineColor = Color.secondary.opacity(0.7)
        static let minimumContrastRatio: Float = 4.5
        static let borderColor = Color.secondary.opacity(0.35)
        static let selectedColumnColor = Color.accentColor.opacity(0.12)
        static let selectedTrainHeaderColor = Color.accentColor.opacity(0.25)
        static let selectedCellRangeColor = Color.accentColor.opacity(0.12)
        static let selectedCellRangeBorderWidth: CGFloat = 1.5
        static let focusedCellBorderWidth: CGFloat = 2
        static let selectionBorderColor = Color.accentColor
        static let headerBackgroundColor = Color.secondary.opacity(0.06)
        static let dropIndicatorWidth: CGFloat = 2
        static let dropIndicatorColor = Color.accentColor
    }

    let grid: TimetableGrid
    let selectedTrainIDs: Set<Train.ID>
    let selectedCellRange: TimetableCellRange?
    let focusedCell: TimetableCell?
    /// 列車をドラッグして落とす位置。列の間の番号で、0 なら最初の列の前を表す。
    let trainDropIndex: Int?

    private let textRenderer: CanvasTextRenderer

    var bodySize: CGSize {
        .init(
            width: CGFloat(grid.trainColumns.count) * Const.cellWidth,
            height: remarkY + Const.remarkHeight
        )
    }

    var rowHeaderWidth: CGFloat { Const.stationColumnWidth }

    var columnHeaderHeight: CGFloat { Const.rowHeight * 2 + Const.trainNameHeight }

    private var remarkY: CGFloat {
        CGFloat(grid.timeRows.count) * Const.rowHeight
    }

    init(
        grid: TimetableGrid,
        selectedTrainIDs: Set<Train.ID> = [],
        selectedCellRange: TimetableCellRange? = nil,
        focusedCell: TimetableCell? = nil,
        trainDropIndex: Int? = nil
    ) {
        self.grid = grid
        self.selectedTrainIDs = selectedTrainIDs
        self.selectedCellRange = selectedCellRange
        self.focusedCell = focusedCell
        self.trainDropIndex = trainDropIndex
        self.textRenderer = .init(fontSize: Const.fontSize)
    }

    func draw(
        _ region: FrozenHeaderRegion,
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        switch region {
        case .corner:
            drawCorner(
                context: context,
                environment: environment
            )
        case .columnHeader:
            drawTrainInfos(
                in: visibleRect,
                context: context,
                environment: environment
            )
            drawDropIndicator(
                height: columnHeaderHeight,
                context: context,
                environment: environment
            )
        case .rowHeader:
            drawStations(
                in: visibleRect,
                context: context,
                environment: environment
            )
        case .body:
            drawTimes(
                in: visibleRect,
                context: context,
                environment: environment
            )
            drawDropIndicator(
                height: bodySize.height,
                context: context,
                environment: environment
            )
        }
    }

    /// `x` は本体と列見出しの x 座標
    func trainID(atX x: CGFloat) -> Train.ID? {
        let columnIndex = columnIndex(atX: x)
        guard grid.trainColumns.indices.contains(columnIndex) else { return nil }

        return grid.trainColumns[columnIndex].trainID
    }

    /// `x` は本体と列見出しの x 座標。列の境界のうち `x` に最も近いものの番号を返す。表の外なら端の番号を返す。
    func trainDropIndex(atX x: CGFloat) -> Int {
        let nearestBoundary = Int((x / Const.cellWidth).rounded())
        return min(
            max(
                nearestBoundary,
                0
            ),
            grid.trainColumns.count
        )
    }

    /// `y` は列見出しの y 座標
    func trainHeaderRow(atY y: CGFloat) -> TrainHeaderRow? {
        switch y {
        case 0..<Const.rowHeight: .number
        case Const.rowHeight..<(Const.rowHeight * 2): .trainType
        case (Const.rowHeight * 2)..<columnHeaderHeight: .name
        default: nil
        }
    }

    func trainID(inRemarkAt point: CGPoint) -> Train.ID? {
        guard (remarkY..<bodySize.height).contains(point.y) else { return nil }

        return trainID(atX: point.x)
    }

    func cell(at point: CGPoint) -> TimetableCell? {
        let rowIndex = rowIndex(atY: point.y)
        guard
            let trainID = trainID(atX: point.x),
            grid.timeRows.indices.contains(rowIndex)
        else { return nil }

        let timeRow = grid.timeRows[rowIndex]
        return .init(
            trainID: trainID,
            stationID: timeRow.stationID,
            kind: timeRow.kind
        )
    }

    /// `cell(at:)` と違い、表の外や備考欄の点では、最も近いセルを返す。セルが 1 つも無ければ `nil` を返す。
    func nearestCell(to point: CGPoint) -> TimetableCell? {
        let hasCells = !grid.trainColumns.isEmpty && !grid.timeRows.isEmpty
        guard hasCells else { return nil }

        let columnIndex = min(
            max(
                columnIndex(atX: point.x),
                0
            ),
            grid.trainColumns.count - 1
        )
        let rowIndex = min(
            max(
                rowIndex(atY: point.y),
                0
            ),
            grid.timeRows.count - 1
        )
        let timeRow = grid.timeRows[rowIndex]
        return .init(
            trainID: grid.trainColumns[columnIndex].trainID,
            stationID: timeRow.stationID,
            kind: timeRow.kind
        )
    }

    func rect(of cell: TimetableCell) -> CGRect? {
        let columnIndex = grid.trainColumns.firstIndex { $0.trainID == cell.trainID }
        let rowIndex = grid.timeRows.firstIndex(
            of: .init(stationID: cell.stationID, kind: cell.kind)
        )
        guard
            let columnIndex,
            let rowIndex
        else { return nil }

        return cellRect(
            columnIndex: columnIndex,
            rowIndex: rowIndex
        )
    }

    func columnRect(of trainID: Train.ID) -> CGRect? {
        let columnIndex = grid.trainColumns.firstIndex { $0.trainID == trainID }
        guard let columnIndex else { return nil }

        return .init(
            x: CGFloat(columnIndex) * Const.cellWidth,
            y: 0,
            width: Const.cellWidth,
            height: bodySize.height
        )
    }

    private func columnIndex(atX x: CGFloat) -> Int {
        Int((x / Const.cellWidth).rounded(.down))
    }

    private func rowIndex(atY y: CGFloat) -> Int {
        Int((y / Const.rowHeight).rounded(.down))
    }

    private func cellRect(
        columnIndex: Int,
        rowIndex: Int
    ) -> CGRect {
        .init(
            x: CGFloat(columnIndex) * Const.cellWidth,
            y: CGFloat(rowIndex) * Const.rowHeight,
            width: Const.cellWidth,
            height: Const.rowHeight
        )
    }

    private func visibleColumnIndices(in visibleRect: CGRect) -> [Int] {
        UniformSpacing(spacing: Const.cellWidth).indices(
            in: visibleRect.minX...visibleRect.maxX,
            through: grid.trainColumns.count - 1
        )
    }

    private func textColor(
        of trainColumn: TimetableGrid.TrainColumn,
        environment: EnvironmentValues
    ) -> CGColor {
        let background = FrozenHeaderCanvas.backgroundColor.resolve(in: environment)
        return Color(trainColumn.textColor)
            .resolve(in: environment)
            .lightened(
                toContrastRatio: Const.minimumContrastRatio,
                against: background
            )
            .cgColor
    }

    private func drawCorner(
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let textColor = Color.secondary.resolve(in: environment).cgColor
        let numberRect = CGRect(
            x: 0,
            y: 0,
            width: Const.stationColumnWidth,
            height: Const.rowHeight
        )
        let typeRect = numberRect.offsetBy(dx: 0, dy: Const.rowHeight)
        let nameRect = CGRect(
            x: 0,
            y: typeRect.maxY,
            width: Const.stationColumnWidth,
            height: Const.trainNameHeight
        )

        context.setFillColor(Const.headerBackgroundColor.resolve(in: environment).cgColor)
        context.fill([numberRect, typeRect, nameRect])
        textRenderer.draw(
            String(localized: "TrainNumber"),
            in: numberRect,
            alignment: .center,
            color: textColor,
            context: context
        )
        textRenderer.draw(
            String(localized: "TrainType"),
            in: typeRect,
            alignment: .center,
            color: textColor,
            context: context
        )
        textRenderer.drawVertically(
            String(localized: "TrainName"),
            in: nameRect.insetBy(dx: Const.textPadding, dy: Const.textPadding),
            color: textColor,
            context: context
        )
        strokeBorders(
            of: [numberRect, typeRect, nameRect],
            environment: environment,
            context: context
        )
    }

    private func drawTrainInfos(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        var borderRects: [CGRect] = []
        for columnIndex in visibleColumnIndices(in: visibleRect) {
            let trainColumn = grid.trainColumns[columnIndex]
            let textColor = textColor(
                of: trainColumn,
                environment: environment
            )
            let numberRect = CGRect(
                x: CGFloat(columnIndex) * Const.cellWidth,
                y: 0,
                width: Const.cellWidth,
                height: Const.rowHeight
            )
            let typeRect = numberRect.offsetBy(dx: 0, dy: Const.rowHeight)
            let nameRect = CGRect(
                x: numberRect.minX,
                y: typeRect.maxY,
                width: Const.cellWidth,
                height: Const.trainNameHeight
            )
            let columnRect = numberRect.union(nameRect)

            let backgroundColor =
                selectedTrainIDs.contains(trainColumn.trainID)
                ? Const.selectedTrainHeaderColor : Const.headerBackgroundColor
            context.setFillColor(backgroundColor.resolve(in: environment).cgColor)
            context.fill(columnRect)
            textRenderer.draw(
                trainColumn.number,
                in: numberRect,
                alignment: .center,
                color: textColor,
                context: context
            )
            textRenderer.draw(
                trainColumn.typeShortName,
                in: typeRect,
                alignment: .center,
                color: textColor,
                context: context
            )
            textRenderer.drawVertically(
                trainColumn.name,
                in: nameRect.insetBy(dx: 0, dy: Const.textPadding),
                color: textColor,
                context: context
            )
            borderRects += [numberRect, typeRect, nameRect]
        }

        strokeBorders(
            of: borderRects,
            environment: environment,
            context: context
        )
    }

    private func drawStations(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let textColor = Color.primary.resolve(in: environment).cgColor
        let labelColor = Color.secondary.resolve(in: environment).cgColor

        var stationRects: [CGRect] = []
        for (stationRow, stationRect) in zip(grid.stationRows, stationRowRects()) {
            guard stationRect.intersects(visibleRect) else { continue }

            drawStationRow(
                stationRow,
                in: stationRect,
                textColor: textColor,
                labelColor: labelColor,
                context: context
            )
            stationRects.append(stationRect)
        }

        let remarkRect = CGRect(
            x: 0,
            y: remarkY,
            width: Const.stationColumnWidth,
            height: Const.remarkHeight
        )
        if remarkRect.intersects(visibleRect) {
            textRenderer.drawVertically(
                String(localized: "Remark"),
                in: remarkRect.insetBy(dx: Const.textPadding, dy: Const.textPadding),
                color: labelColor,
                context: context
            )
            stationRects.append(remarkRect)
        }

        strokeBorders(
            of: stationRects,
            environment: environment,
            context: context
        )
        strokeBoundaryLines(
            from: 0,
            to: Const.stationColumnWidth,
            environment: environment,
            context: context
        )
    }

    private func drawStationRow(
        _ stationRow: TimetableGrid.StationRow,
        in stationRect: CGRect,
        textColor: CGColor,
        labelColor: CGColor,
        context: CGContext
    ) {
        let textRect = stationRect.insetBy(dx: Const.textPadding, dy: 0)
        let labelRects = stationRow.timeKinds.indices.map { index in
            CGRect(
                x: textRect.minX,
                y: stationRect.minY + CGFloat(index) * Const.rowHeight,
                width: textRect.width,
                height: Const.rowHeight
            )
        }
        let labelWidth = textRenderer.maxWidth(of: stationRow.timeKinds.map(\.label))
        let nameRect = CGRect(
            x: textRect.minX,
            y: textRect.minY,
            width: max(0, textRect.width - labelWidth - Const.textPadding),
            height: textRect.height
        )

        textRenderer.draw(
            stationRow.name,
            in: nameRect,
            alignment: .leading,
            color: textColor,
            context: context
        )
        for (timeKind, labelRect) in zip(stationRow.timeKinds, labelRects) {
            textRenderer.draw(
                timeKind.label,
                in: labelRect,
                alignment: .trailing,
                color: labelColor,
                context: context
            )
        }
    }

    private func drawTimes(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let columnIndices = visibleColumnIndices(in: visibleRect)
        let selectedCellRangeRect = selectedCellRange.flatMap { range in
            rect(of: range.anchorCell).flatMap { anchorRect in
                rect(of: range.focusedCell).map(anchorRect.union)
            }
        }
        let focusedRect = focusedCell.flatMap(rect)

        fillSelection(
            selectedCellRangeRect: selectedCellRangeRect,
            focusedRect: focusedRect,
            columnIndices: columnIndices,
            context: context,
            environment: environment
        )
        drawTimeCells(
            in: visibleRect,
            columnIndices: columnIndices,
            context: context,
            environment: environment
        )
        strokeBoundaryLines(
            from: visibleRect.minX,
            to: min(visibleRect.maxX, bodySize.width),
            environment: environment,
            context: context
        )
        strokeSelectionBorders(
            selectedCellRangeRect: selectedCellRangeRect,
            focusedRect: focusedRect,
            context: context,
            environment: environment
        )
    }

    private func fillSelection(
        selectedCellRangeRect: CGRect?,
        focusedRect: CGRect?,
        columnIndices: [Int],
        context: CGContext,
        environment: EnvironmentValues
    ) {
        if let selectedCellRangeRect {
            context.setFillColor(Const.selectedCellRangeColor.resolve(in: environment).cgColor)
            context.fill(selectedCellRangeRect)
        } else {
            let selectedColumnRects =
                columnIndices
                .filter { selectedTrainIDs.contains(grid.trainColumns[$0].trainID) }
                .map { columnIndex in
                    CGRect(
                        x: CGFloat(columnIndex) * Const.cellWidth,
                        y: 0,
                        width: Const.cellWidth,
                        height: bodySize.height
                    )
                }
            context.setFillColor(Const.selectedColumnColor.resolve(in: environment).cgColor)
            context.fill(selectedColumnRects)
        }
        if let focusedRect {
            let backgroundColor = FrozenHeaderCanvas.backgroundColor.resolve(in: environment)
            context.setFillColor(backgroundColor.cgColor)
            context.fill(focusedRect)
        }
    }

    private func drawTimeCells(
        in visibleRect: CGRect,
        columnIndices: [Int],
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let rowIndices = UniformSpacing(spacing: Const.rowHeight).indices(
            in: visibleRect.minY...visibleRect.maxY,
            through: grid.timeRows.count - 1
        )

        var borderRects: [CGRect] = []
        for columnIndex in columnIndices {
            let trainColumn = grid.trainColumns[columnIndex]
            let textColor = textColor(
                of: trainColumn,
                environment: environment
            )

            for rowIndex in rowIndices {
                let cellRect = cellRect(
                    columnIndex: columnIndex,
                    rowIndex: rowIndex
                )
                textRenderer.draw(
                    trainColumn.times[rowIndex],
                    in: cellRect,
                    alignment: .center,
                    color: textColor,
                    context: context
                )
                borderRects.append(cellRect)
            }

            let remarkRect = CGRect(
                x: CGFloat(columnIndex) * Const.cellWidth,
                y: remarkY,
                width: Const.cellWidth,
                height: Const.remarkHeight
            )
            guard remarkRect.intersects(visibleRect) else { continue }

            textRenderer.drawVertically(
                trainColumn.remark,
                in: remarkRect.insetBy(dx: 0, dy: Const.textPadding),
                maxColumnCount: Const.remarkMaxColumnCount,
                color: textColor,
                context: context
            )
            borderRects.append(remarkRect)
        }

        strokeBorders(
            of: borderRects,
            environment: environment,
            context: context
        )
    }

    private func strokeSelectionBorders(
        selectedCellRangeRect: CGRect?,
        focusedRect: CGRect?,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        context.setStrokeColor(Const.selectionBorderColor.resolve(in: environment).cgColor)
        let hasMultipleSelectedCells =
            selectedCellRange.map { range in range.anchorCell != range.focusedCell } ?? false
        if let selectedCellRangeRect, hasMultipleSelectedCells {
            let inset = Const.selectedCellRangeBorderWidth / 2
            context.setLineWidth(Const.selectedCellRangeBorderWidth)
            context.stroke(
                selectedCellRangeRect.insetBy(
                    dx: inset,
                    dy: inset
                )
            )
        }
        if let focusedRect {
            let inset = Const.focusedCellBorderWidth / 2
            context.setLineWidth(Const.focusedCellBorderWidth)
            context.stroke(
                focusedRect.insetBy(
                    dx: inset,
                    dy: inset
                )
            )
        }
    }

    private func stationRowRects() -> [CGRect] {
        var rowY: CGFloat = 0
        return grid.stationRows.map { stationRow in
            let rect = CGRect(
                x: 0,
                y: rowY,
                width: Const.stationColumnWidth,
                height: CGFloat(stationRow.timeKinds.count) * Const.rowHeight
            )
            rowY = rect.maxY
            return rect
        }
    }

    private func strokeBoundaryLines(
        from minX: CGFloat,
        to maxX: CGFloat,
        environment: EnvironmentValues,
        context: CGContext
    ) {
        var segments: [CGPoint] = []
        for (stationRow, stationRect) in zip(grid.stationRows, stationRowRects()) {
            guard stationRow.hasBoundaryLineBelow else { continue }

            segments += [
                CGPoint(x: minX, y: stationRect.maxY),
                CGPoint(x: maxX, y: stationRect.maxY),
            ]
        }
        guard !segments.isEmpty else { return }

        context.setStrokeColor(Const.boundaryLineColor.resolve(in: environment).cgColor)
        context.setLineWidth(Const.boundaryLineWidth)
        context.strokeLineSegments(between: segments)
    }

    private func drawDropIndicator(
        height: CGFloat,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        guard let trainDropIndex else { return }

        let centerX = CGFloat(trainDropIndex) * Const.cellWidth
        let indicatorMinX = min(
            max(
                centerX - Const.dropIndicatorWidth / 2,
                0
            ),
            bodySize.width - Const.dropIndicatorWidth
        )
        let indicatorRect = CGRect(
            x: indicatorMinX,
            y: 0,
            width: Const.dropIndicatorWidth,
            height: height
        )
        context.setFillColor(Const.dropIndicatorColor.resolve(in: environment).cgColor)
        context.fill(indicatorRect)
    }

    private func strokeBorders(
        of rects: [CGRect],
        environment: EnvironmentValues,
        context: CGContext
    ) {
        let inset = Const.borderWidth / 2

        context.setStrokeColor(Const.borderColor.resolve(in: environment).cgColor)
        context.setLineWidth(Const.borderWidth)
        context.addRects(rects.map { $0.insetBy(dx: inset, dy: inset) })
        context.strokePath()
    }
}

extension TimetableCanvasContent {
    enum TrainHeaderRow {
        case number
        case trainType
        case name
    }
}
