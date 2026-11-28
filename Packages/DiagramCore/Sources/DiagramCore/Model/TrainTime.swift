import Foundation

/// 日付をまたぐ列車では大小が逆転するため、`Comparable` に準拠しない。前後は `elapsed(since:)` で比べる。
public struct TrainTime: Hashable, Sendable {
    static let secondsPerDay = 86_400

    public private(set) var secondsSinceMidnight: Int

    public var hour: Int { secondsSinceMidnight / 3600 }

    public var minute: Int { secondsSinceMidnight % 3600 / 60 }

    public var second: Int { secondsSinceMidnight % 60 }

    public var timetableText: String {
        let minuteText = minute < 10 ? "0\(minute)" : "\(minute)"
        return "\(hour)\(minuteText)"
    }

    public init(secondsSinceMidnight: Int) {
        self.secondsSinceMidnight = Self.wrapped(secondsSinceMidnight)
    }

    public init?(
        hour: Int,
        minute: Int,
        second: Int = 0
    ) {
        let isValid =
            (0..<24).contains(hour)
            && (0..<60).contains(minute)
            && (0..<60).contains(second)
        guard isValid else { return nil }

        secondsSinceMidnight = hour * 3600 + minute * 60 + second
    }

    /// `1023`・`923`・`10:23` の形の時刻。
    public init(timetableText text: String) throws {
        let trimmedText = text.trimmingCharacters(in: .whitespaces)
        let digits = trimmedText.filter { $0 != ":" }
        let isDigitsOnly = digits.allSatisfy { $0.isASCII && $0.isNumber }
        guard
            isDigitsOnly,
            (3...4).contains(digits.count)
        else { throw RouteEditingError.invalidTimeInput(trimmedText) }

        let hour = Int(digits.dropLast(2)) ?? -1
        let minute = Int(digits.suffix(2)) ?? -1
        let time = TrainTime(hour: hour, minute: minute)
        guard let time else { throw RouteEditingError.invalidTimeInput(trimmedText) }

        self = time
    }

    public func adding(minutes: Int) -> TrainTime {
        adding(.seconds(minutes * 60))
    }

    func adding(_ offset: Duration) -> TrainTime {
        .init(secondsSinceMidnight: secondsSinceMidnight + Int(offset.components.seconds))
    }

    /// `baseTime` から進んだ時間。`baseTime` より前の時刻は、翌日の時刻として扱う。
    public func elapsed(since baseTime: TrainTime) -> Duration {
        let seconds = Self.wrapped(secondsSinceMidnight - baseTime.secondsSinceMidnight)
        return .seconds(seconds)
    }

    private static func wrapped(_ seconds: Int) -> Int {
        let remainder = seconds % secondsPerDay
        return remainder < 0 ? remainder + secondsPerDay : remainder
    }
}
