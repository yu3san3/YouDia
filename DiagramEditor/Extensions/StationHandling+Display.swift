import DiagramCore
import Foundation

extension StationHandling {
    static let displayOrder: [StationHandling] = [
        .stop,
        .pass,
        .notGoThrough,
        .notOperated,
    ]

    var title: LocalizedStringResource {
        switch self {
        case .stop: "MarkAsStop"
        case .pass: "MarkAsPass"
        case .notGoThrough: "MarkAsNotGoThrough"
        case .notOperated: "MarkAsNotOperated"
        }
    }
}
