import Foundation
import OuDiaRouteConversion

extension OuDiaFileWritingError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .unknownTrainType:
            String(localized: "UnknownTrainTypeOnSave")
        }
    }
}
