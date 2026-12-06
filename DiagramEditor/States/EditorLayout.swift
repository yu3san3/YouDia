import SwiftUI

enum EditorLayout: String, CaseIterable, Hashable {
    case timetable
    case diagram
    case splitVertically
    case splitHorizontally

    static let defaultSplit = EditorLayout.splitHorizontally

    var title: LocalizedStringKey {
        switch self {
        case .timetable: "TimetableOnly"
        case .diagram: "DiagramOnly"
        case .splitVertically: "SplitVertically"
        case .splitHorizontally: "SplitHorizontally"
        }
    }

    var showsTimetable: Bool { self != .diagram }

    var showsDiagram: Bool { self != .timetable }

    var systemImage: String {
        switch self {
        case .timetable: "tablecells"
        case .diagram: "chart.xyaxis.line"
        case .splitVertically: "rectangle.split.1x2"
        case .splitHorizontally: "rectangle.split.2x1"
        }
    }
}
