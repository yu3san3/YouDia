import DiagramCore
import Testing

struct StationTests {
    @Test(
        "時刻形式と列車の向きを指定した場合、時刻表に出す時刻の種類が返る",
        arguments: [
            (Station.TimeFormat.departure, TrainDirection.down, [StationTime.TimeKind.departure]),
            (.departure, .up, [.departure]),
            (.arrivalAndDeparture, .down, [.arrival, .departure]),
            (.arrivalAndDeparture, .up, [.arrival, .departure]),
            (.arrivalForDown, .down, [.arrival]),
            (.arrivalForDown, .up, [.departure]),
            (.arrivalForUp, .down, [.departure]),
            (.arrivalForUp, .up, [.arrival]),
        ]
    )
    func timeKinds(
        format: Station.TimeFormat,
        direction: TrainDirection,
        expectedKinds: [StationTime.TimeKind]
    ) {
        let kinds = format.timeKinds(for: direction)

        #expect(kinds == expectedKinds)
    }
}
