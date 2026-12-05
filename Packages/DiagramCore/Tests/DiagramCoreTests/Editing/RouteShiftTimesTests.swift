import DiagramCore
import Testing

struct RouteShiftTimesTests {
    private static let specs: [StationSpec] = [
        .stop(departure: "10:00"),
        .pass,
        .notOperated,
        .stop(arrival: "10:20", departure: "10:21"),
        .stop(arrival: "10:30"),
    ]

    @Test(
        "4 駅目から以降を +1 分ずらした場合、列車の進む向きで 4 駅目以降の着時刻と発時刻が 1 分遅くなり、手前の駅と通過・運行なしの駅は変わらない",
        arguments: TrainDirection.allCases
    )
    func shiftStationAndLater(direction: TrainDirection) throws {
        var fixture = RouteFixture.make(
            stationCount: 5,
            trains: [.init(direction: direction, times: Self.specs)]
        )
        let orderedStationIDs = fixture.orderedStationIDs(of: direction)

        try fixture.route.shiftTimes(
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            by: 1,
            scope: .stationAndLater(orderedStationIDs[3])
        )

        let expected: [StationSpec] = [
            .stop(departure: "10:00"),
            .pass,
            .notOperated,
            .stop(arrival: "10:21", departure: "10:22"),
            .stop(arrival: "10:31"),
        ]
        let expectedTimes = expected.stationTimes
        let actualTimes = fixture.stationTimes(ofTrain: fixture.trainID)
        #expect(actualTimes == expectedTimes)
    }
}
