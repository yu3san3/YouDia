import CoreGraphics
import SwiftUI

extension TimetableWorkspaceView {
    struct PaneSplit {
        let totalLength: CGFloat
        let dividerThickness: CGFloat
        let minPaneLength: CGFloat

        private var availableLength: CGFloat {
            max(0, totalLength - dividerThickness)
        }

        private var firstPaneLengthRange: ClosedRange<CGFloat> {
            let upperBound = max(minPaneLength, availableLength - minPaneLength)
            return minPaneLength...upperBound
        }

        func firstPaneLength(fraction: CGFloat) -> CGFloat {
            clamped(fraction * availableLength)
        }

        func fraction(firstPaneLength: CGFloat) -> CGFloat {
            guard availableLength > 0 else { return 0 }

            return clamped(firstPaneLength) / availableLength
        }

        private func clamped(_ length: CGFloat) -> CGFloat {
            min(
                max(
                    length,
                    firstPaneLengthRange.lowerBound
                ),
                firstPaneLengthRange.upperBound
            )
        }
    }
}
