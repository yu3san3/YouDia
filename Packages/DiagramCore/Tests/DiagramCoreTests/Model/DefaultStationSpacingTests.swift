import DiagramCore
import Testing

struct DefaultStationSpacingTests {
    @Test(
        "範囲外の分を渡した場合、分が 1〜30 の近い端になり、範囲内の分はそのままになる",
        arguments: [
            (0, 1),
            (31, 30),
            (5, 5),
        ]
    )
    func clampMinutes(
        minutes: Int,
        expectedMinutes: Int
    ) {
        let spacing = DefaultStationSpacing(minutes: minutes)

        #expect(spacing.minutes == expectedMinutes)
    }
}
