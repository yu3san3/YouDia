import DiagramCore
import Foundation

extension RouteEditingError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .invalidTimeInput(text):
            String(localized: "InvalidTimeInput \(text)")
        case .cannotJoinTrain:
            String(localized: "CannotJoinTrainReason")
        case .cannotSplitTrain:
            String(localized: "CannotSplitTrainReason")
        case .trainTypeInUse:
            String(localized: "CannotDeleteTrainTypeInUse")
        case .lastTrainType:
            String(localized: "CannotDeleteLastTrainType")
        // 画面が対象の存在と残りの数を確かめてから編集を呼ぶため、ユーザの操作ではほぼ起きない
        case .timetableNotFound,
            .trainNotFound,
            .stationNotFound,
            .trainTypeNotFound,
            .lastTimetable:
            String(localized: "EditingTargetNotFound")
        }
    }
}
