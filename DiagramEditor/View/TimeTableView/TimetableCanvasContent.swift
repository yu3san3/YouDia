import CoreGraphics
import SwiftUI

struct TimetableCanvasContent: FrozenHeaderCanvasContent {
    private enum Const {
        static let cellWidth: CGFloat = 40
        static let rowHeight: CGFloat = 20
        static let stationColumnWidth: CGFloat = 80
        static let trainNameHeight: CGFloat = 120
        static let remarkHeight: CGFloat = 120
        static let fontSize: CGFloat = 10
        static let textPadding: CGFloat = 3
        static let borderWidth: CGFloat = 1

        static let cornerBorderColor = Color.orange
        static let trainInfoBorderColor = Color.red
        static let stationBorderColor = Color.blue
        static let remarkLabelBorderColor = Color.brown
        static let timeBorderColor = Color.green
        static let remarkBorderColor = Color.yellow
    }

    private let grid: TimetableGrid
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
        CGFloat(grid.timeRowCount) * Const.rowHeight
    }

    init(grid: TimetableGrid) {
        self.grid = grid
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
        }
    }

    private func visibleColumnIndices(in visibleRect: CGRect) -> [Int] {
        UniformSpacing(spacing: Const.cellWidth).indices(
            in: visibleRect.minX...visibleRect.maxX,
            through: grid.trainColumns.count - 1
        )
    }

    private func drawCorner(
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let textColor = Color.primary.resolve(in: environment).cgColor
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
            color: Const.cornerBorderColor.resolve(in: environment).cgColor,
            context: context
        )
    }

    private func drawTrainInfos(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let textColor = Color.primary.resolve(in: environment).cgColor

        var borderRects: [CGRect] = []
        for columnIndex in visibleColumnIndices(in: visibleRect) {
            let trainColumn = grid.trainColumns[columnIndex]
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
            color: Const.trainInfoBorderColor.resolve(in: environment).cgColor,
            context: context
        )
    }

    private func drawStations(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let textColor = Color.primary.resolve(in: environment).cgColor

        var stationRects: [CGRect] = []
        var rowY: CGFloat = 0
        for stationRow in grid.stationRows {
            let stationRect = CGRect(
                x: 0,
                y: rowY,
                width: Const.stationColumnWidth,
                height: CGFloat(stationRow.timeKinds.count) * Const.rowHeight
            )
            rowY = stationRect.maxY
            guard stationRect.intersects(visibleRect) else { continue }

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
                    color: textColor,
                    context: context
                )
            }
            stationRects.append(stationRect)
        }

        strokeBorders(
            of: stationRects,
            color: Const.stationBorderColor.resolve(in: environment).cgColor,
            context: context
        )

        let remarkRect = CGRect(
            x: 0,
            y: remarkY,
            width: Const.stationColumnWidth,
            height: Const.remarkHeight
        )
        guard remarkRect.intersects(visibleRect) else { return }

        textRenderer.drawVertically(
            String(localized: "Remark"),
            in: remarkRect.insetBy(dx: Const.textPadding, dy: Const.textPadding),
            color: textColor,
            context: context
        )
        strokeBorders(
            of: [remarkRect],
            color: Const.remarkLabelBorderColor.resolve(in: environment).cgColor,
            context: context
        )
    }

    private func drawTimes(
        in visibleRect: CGRect,
        context: CGContext,
        environment: EnvironmentValues
    ) {
        let textColor = Color.primary.resolve(in: environment).cgColor
        let columnIndices = visibleColumnIndices(in: visibleRect)
        let rowIndices = UniformSpacing(spacing: Const.rowHeight).indices(
            in: visibleRect.minY...visibleRect.maxY,
            through: grid.timeRowCount - 1
        )

        var timeRects: [CGRect] = []
        var remarkRects: [CGRect] = []
        for columnIndex in columnIndices {
            let trainColumn = grid.trainColumns[columnIndex]
            let x = CGFloat(columnIndex) * Const.cellWidth

            for rowIndex in rowIndices {
                let cellRect = CGRect(
                    x: x,
                    y: CGFloat(rowIndex) * Const.rowHeight,
                    width: Const.cellWidth,
                    height: Const.rowHeight
                )
                textRenderer.draw(
                    trainColumn.times[rowIndex],
                    in: cellRect,
                    alignment: .center,
                    color: textColor,
                    context: context
                )
                timeRects.append(cellRect)
            }

            let remarkRect = CGRect(
                x: x,
                y: remarkY,
                width: Const.cellWidth,
                height: Const.remarkHeight
            )
            guard remarkRect.intersects(visibleRect) else { continue }

            textRenderer.drawVertically(
                trainColumn.remark,
                in: remarkRect.insetBy(dx: 0, dy: Const.textPadding),
                color: textColor,
                context: context
            )
            remarkRects.append(remarkRect)
        }

        strokeBorders(
            of: timeRects,
            color: Const.timeBorderColor.resolve(in: environment).cgColor,
            context: context
        )
        strokeBorders(
            of: remarkRects,
            color: Const.remarkBorderColor.resolve(in: environment).cgColor,
            context: context
        )
    }

    private func strokeBorders(
        of rects: [CGRect],
        color: CGColor,
        context: CGContext
    ) {
        let inset = Const.borderWidth / 2

        context.setStrokeColor(color)
        context.setLineWidth(Const.borderWidth)
        context.addRects(rects.map { $0.insetBy(dx: inset, dy: inset) })
        context.strokePath()
    }
}
