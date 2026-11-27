import DiagramCore
import SwiftUI

extension TrainType.LineStyle {
    var dashPattern: [CGFloat] {
        switch self {
        case .solid: []
        case .dashed: [5, 2]
        case .dotted: [2, 2]
        case .dashDotted: [5, 2, 2, 2]
        }
    }
}
