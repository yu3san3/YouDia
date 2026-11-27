import DiagramCore
import SwiftUI

extension Color {
    init(_ rgbColor: DiagramCore.RGBColor) {
        self.init(
            red: Double(rgbColor.red) / 255,
            green: Double(rgbColor.green) / 255,
            blue: Double(rgbColor.blue) / 255
        )
    }
}

extension DiagramCore.RGBColor {
    init(_ resolvedColor: Color.Resolved) {
        let toComponent = { (value: Float) in
            UInt8((min(max(value, 0), 1) * 255).rounded())
        }
        self.init(
            red: toComponent(resolvedColor.red),
            green: toComponent(resolvedColor.green),
            blue: toComponent(resolvedColor.blue)
        )
    }
}
