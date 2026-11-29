import DiagramCore
import Testing

struct TrainTimeTests {
    @Test("23:59 に 1 分足した場合、0:00 になる")
    func addingWrapsAtMidnight() throws {
        let time = try #require(TrainTime(hour: 23, minute: 59))
        let result = time.adding(minutes: 1)

        #expect(result.secondsSinceMidnight == 0)
    }

    @Test("0:00 から 1 分引いた場合、23:59 になる")
    func subtractingWrapsAtMidnight() {
        let time = TrainTime(secondsSinceMidnight: 0)
        let result = time.adding(minutes: -1)

        let expected = TrainTime(hour: 23, minute: 59)
        #expect(result == expected)
    }

    @Test("基準より前の時刻の経過時間は、翌日の時刻として数える")
    func elapsedAcrossMidnight() throws {
        let baseTime = try #require(TrainTime(hour: 23, minute: 50))
        let time = try #require(TrainTime(hour: 0, minute: 10))
        let elapsed = time.elapsed(since: baseTime)

        #expect(elapsed == .seconds(20 * 60))
    }
}
