import DiagramCore
import Foundation

extension StationHandling {
    var title: LocalizedStringResource {
        switch self {
        case .stop: "MarkAsStop"
        case .pass: "MarkAsPass"
        case .notGoThrough: "MarkAsNotGoThrough"
        case .notOperated: "MarkAsNotOperated"
        }
    }
}
