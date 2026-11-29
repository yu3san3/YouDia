import SwiftUI
import Testing

@testable import DiagramEditor

struct ColorResolvedContrastTests {
    private let black = Color.Resolved(red: 0, green: 0, blue: 0)

    @Test("暗い背景でコントラスト比が足りない場合、色の相対輝度がコントラスト比を満たす値まで上がる")
    func lightenOnDarkBackground() {
        let background = Color.Resolved(red: 0.12, green: 0.12, blue: 0.12)
        let backgroundLuminance = background.linearRed

        let lightened = black.lightened(
            toContrastRatio: 4.5,
            against: background
        )

        let luminance = lightened.linearRed
        let contrastRatio = (luminance + 0.05) / (backgroundLuminance + 0.05)
        #expect(abs(contrastRatio - 4.5) < 0.001)
    }

    @Test("明るい背景の場合、色が変わらない")
    func keepOnLightBackground() {
        let yellow = Color.Resolved(red: 1, green: 1, blue: 0)
        let white = Color.Resolved(red: 1, green: 1, blue: 1)

        let lightened = yellow.lightened(
            toContrastRatio: 4.5,
            against: white
        )

        #expect(lightened == yellow)
    }
}
