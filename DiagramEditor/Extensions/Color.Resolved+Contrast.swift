import SwiftUI

extension Color.Resolved {
    /// 比が足りている場合と、白を混ぜても比が上がらない明るい背景の場合は、そのまま返す。
    func lightened(
        toContrastRatio minimumRatio: Float,
        against background: Color.Resolved
    ) -> Color.Resolved {
        let targetLuminance = minimumRatio * (background.relativeLuminance + 0.05) - 0.05
        guard
            relativeLuminance < targetLuminance,
            targetLuminance <= 1
        else { return self }

        let whiteRatio = (targetLuminance - relativeLuminance) / (1 - relativeLuminance)
        let blend = { (component: Float) in component + (1 - component) * whiteRatio }

        return .init(
            colorSpace: .sRGBLinear,
            red: blend(linearRed),
            green: blend(linearGreen),
            blue: blend(linearBlue),
            opacity: opacity
        )
    }

    private var relativeLuminance: Float {
        0.2126 * linearRed + 0.7152 * linearGreen + 0.0722 * linearBlue
    }
}
