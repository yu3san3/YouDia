public struct DefaultStationSpacing: Equatable, Sendable {
    public static let minutesRange = 1...30
    public static let standard = DefaultStationSpacing(minutes: 1)

    public let minutes: Int

    /// `minutes` を `minutesRange` に収める。
    public init(minutes: Int) {
        let lowerBoundedMinutes = max(
            minutes,
            Self.minutesRange.lowerBound
        )
        self.minutes = min(
            lowerBoundedMinutes,
            Self.minutesRange.upperBound
        )
    }
}
