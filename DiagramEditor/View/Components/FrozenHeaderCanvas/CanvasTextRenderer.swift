import CoreGraphics
import CoreText
import Foundation

/// y 軸が下向きの `CGContext` に、1 つのフォントで文字列を描く。
final class CanvasTextRenderer {
    private enum Const {
        static let verticalColumnPitchRatio: CGFloat = 1.5
    }

    enum HorizontalAlignment {
        case leading
        case center
        case trailing
    }

    struct Outline {
        let color: CGColor
        /// 文字の輪郭から外側へ広げる幅
        let width: CGFloat
    }

    private let font: CTFont
    private var lineCache: [LineCacheKey: CTLine] = [:]

    private var lineHeight: CGFloat {
        CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
    }

    init(
        fontSize: CGFloat,
        fontType: CTFontUIFontType = .system
    ) {
        let systemFont = CTFontCreateUIFontForLanguage(
            fontType,
            fontSize,
            nil
        )
        font =
            systemFont
            ?? CTFontCreateWithName(
                "Helvetica" as CFString,
                fontSize,
                nil
            )
    }

    /// 文字列を `rect` の上下中央に 1 行で描く。`rect` の幅に収まらない部分は省略記号に置き換える。
    func draw(
        _ text: String,
        in rect: CGRect,
        alignment: HorizontalAlignment,
        color: CGColor,
        context: CGContext
    ) {
        guard !text.isEmpty else { return }

        let line = cachedLine(
            text: text,
            maxWidth: rect.width,
            glyphForm: .horizontal
        )
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        let x: CGFloat =
            switch alignment {
            case .leading: rect.minX
            case .center: rect.midX - width / 2
            case .trailing: rect.maxX - width
            }
        let baselineY = rect.midY + (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2

        context.setFillColor(color)
        context.textMatrix = .init(scaleX: 1, y: -1)
        context.textPosition = .init(x: x, y: baselineY)
        CTLineDraw(line, context)
    }

    /// 文字列を、ベースラインの左端を `origin` に合わせて省略せずに 1 行で描く。
    func draw(
        _ text: String,
        baselineOrigin origin: CGPoint,
        color: CGColor,
        outline: Outline? = nil,
        context: CGContext
    ) {
        guard !text.isEmpty else { return }

        let line = cachedLine(
            text: text,
            maxWidth: .greatestFiniteMagnitude,
            glyphForm: .horizontal
        )
        context.textMatrix = .init(scaleX: 1, y: -1)

        if let outline {
            context.saveGState()
            context.setTextDrawingMode(.stroke)
            context.setStrokeColor(outline.color)
            context.setLineWidth(outline.width * 2)
            context.setLineJoin(.round)
            context.textPosition = origin
            CTLineDraw(
                line,
                context
            )
            context.restoreGState()
        }

        context.setFillColor(color)
        context.textPosition = origin
        CTLineDraw(
            line,
            context
        )
    }

    /// 省略せずに 1 行で描いたときの幅
    func width(of text: String) -> CGFloat {
        CTLineGetTypographicBounds(
            cachedLine(
                text: text,
                maxWidth: .greatestFiniteMagnitude,
                glyphForm: .horizontal
            ),
            nil,
            nil,
            nil
        )
    }

    func maxWidth(of texts: [String]) -> CGFloat {
        texts
            .map { text in
                let line = makeLine(
                    text: text,
                    maxWidth: .greatestFiniteMagnitude,
                    glyphForm: .horizontal
                )
                return CTLineGetTypographicBounds(line, nil, nil, nil)
            }
            .max() ?? 0
    }

    func drawVertically(
        _ text: String,
        in rect: CGRect,
        maxColumnCount: Int = 1,
        color: CGColor,
        context: CGContext
    ) {
        let layout = VerticalTextLayout(
            rowCount: Int((rect.height / lineHeight).rounded(.down)),
            maxColumnCount: maxColumnCount
        )
        let columns = layout.columns(of: text)
        guard !columns.isEmpty else { return }

        let columnCount = CGFloat(columns.count)
        let columnWidth = min(
            CTFontGetSize(font) * Const.verticalColumnPitchRatio,
            rect.width / columnCount
        )
        let firstColumnMinX = rect.midX + columnWidth * columnCount / 2 - columnWidth
        for (columnIndex, column) in columns.enumerated() {
            for (rowIndex, character) in column.enumerated() {
                let characterRect = CGRect(
                    x: firstColumnMinX - CGFloat(columnIndex) * columnWidth,
                    y: rect.minY + CGFloat(rowIndex) * lineHeight,
                    width: columnWidth,
                    height: lineHeight
                )
                switch VerticalGlyphOrientation(character) {
                case .upright:
                    draw(
                        String(character),
                        in: characterRect,
                        alignment: .center,
                        color: color,
                        context: context
                    )
                case .sideways:
                    drawSideways(
                        character,
                        centeredIn: characterRect,
                        color: color,
                        context: context
                    )
                case .verticalForm:
                    drawVerticalForm(
                        of: character,
                        centeredIn: characterRect,
                        color: color,
                        context: context
                    )
                }
            }
        }
    }

    private func drawSideways(
        _ character: Character,
        centeredIn rect: CGRect,
        color: CGColor,
        context: CGContext
    ) {
        let line = cachedLine(
            text: String(character),
            maxWidth: .greatestFiniteMagnitude,
            glyphForm: .horizontal
        )
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)

        context.saveGState()
        context.translateBy(
            x: rect.midX,
            y: rect.midY
        )
        context.rotate(by: .pi / 2)
        context.setFillColor(color)
        context.textMatrix = .init(scaleX: 1, y: -1)
        context.textPosition = .init(
            x: -width / 2,
            y: (CTFontGetAscent(font) - CTFontGetDescent(font)) / 2
        )
        CTLineDraw(line, context)
        context.restoreGState()
    }

    private func drawVerticalForm(
        of character: Character,
        centeredIn rect: CGRect,
        color: CGColor,
        context: CGContext
    ) {
        let line = cachedLine(
            text: String(character),
            maxWidth: .greatestFiniteMagnitude,
            glyphForm: .vertical
        )
        let advance = CTLineGetTypographicBounds(line, nil, nil, nil)

        context.saveGState()
        context.translateBy(
            x: rect.midX,
            y: rect.midY
        )
        context.rotate(by: -.pi / 2)
        context.setFillColor(color)
        context.textMatrix = .init(scaleX: 1, y: -1)
        context.textPosition = .init(
            x: advance / 2,
            y: 0
        )
        CTLineDraw(line, context)
        context.restoreGState()
    }

    private func cachedLine(
        text: String,
        maxWidth: CGFloat,
        glyphForm: GlyphForm
    ) -> CTLine {
        let cacheKey = LineCacheKey(
            text: text,
            maxWidth: maxWidth,
            glyphForm: glyphForm
        )
        if let line = lineCache[cacheKey] {
            return line
        }

        let line = makeLine(
            text: text,
            maxWidth: maxWidth,
            glyphForm: glyphForm
        )
        lineCache[cacheKey] = line
        return line
    }

    private func makeLine(
        text: String,
        maxWidth: CGFloat,
        glyphForm: GlyphForm
    ) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            kCTFontAttributeName as NSAttributedString.Key: font,
            kCTForegroundColorFromContextAttributeName as NSAttributedString.Key: true,
            kCTVerticalFormsAttributeName as NSAttributedString.Key: glyphForm == .vertical,
        ]
        let line = CTLineCreateWithAttributedString(
            NSAttributedString(
                string: text,
                attributes: attributes
            )
        )
        let ellipsis = CTLineCreateWithAttributedString(
            NSAttributedString(
                string: "…",
                attributes: attributes
            )
        )

        return CTLineCreateTruncatedLine(
            line,
            maxWidth,
            .end,
            ellipsis
        ) ?? line
    }

    private enum GlyphForm {
        case horizontal
        case vertical
    }

    private struct LineCacheKey: Hashable {
        let text: String
        let maxWidth: CGFloat
        let glyphForm: GlyphForm
    }
}
