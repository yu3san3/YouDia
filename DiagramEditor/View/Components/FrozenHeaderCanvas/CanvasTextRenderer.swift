import CoreGraphics
import CoreText
import Foundation

/// y 軸が下向きの `CGContext` に、1 つのフォントで文字列を描く。
final class CanvasTextRenderer {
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
            maxWidth: rect.width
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
            maxWidth: .greatestFiniteMagnitude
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
                maxWidth: .greatestFiniteMagnitude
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
                    maxWidth: .greatestFiniteMagnitude
                )
                return CTLineGetTypographicBounds(line, nil, nil, nil)
            }
            .max() ?? 0
    }

    /// 文字列を 1 文字ずつ縦に並べ、`rect` の上端から描く。`rect` からはみ出す文字は描かない。
    func drawVertically(
        _ text: String,
        in rect: CGRect,
        color: CGColor,
        context: CGContext
    ) {
        for (index, character) in text.enumerated() {
            let characterRect = CGRect(
                x: rect.minX,
                y: rect.minY + CGFloat(index) * lineHeight,
                width: rect.width,
                height: lineHeight
            )
            guard characterRect.maxY <= rect.maxY else { return }

            draw(
                String(character),
                in: characterRect,
                alignment: .center,
                color: color,
                context: context
            )
        }
    }

    private func cachedLine(
        text: String,
        maxWidth: CGFloat
    ) -> CTLine {
        let cacheKey = LineCacheKey(
            text: text,
            maxWidth: maxWidth
        )
        if let line = lineCache[cacheKey] {
            return line
        }

        let line = makeLine(
            text: text,
            maxWidth: maxWidth
        )
        lineCache[cacheKey] = line
        return line
    }

    private func makeLine(
        text: String,
        maxWidth: CGFloat
    ) -> CTLine {
        let attributes: [NSAttributedString.Key: Any] = [
            kCTFontAttributeName as NSAttributedString.Key: font,
            kCTForegroundColorFromContextAttributeName as NSAttributedString.Key: true,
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

    private struct LineCacheKey: Hashable {
        let text: String
        let maxWidth: CGFloat
    }
}
