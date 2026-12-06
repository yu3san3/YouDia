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
        "4 駅目の着時刻から以降を +1 分ずらした場合、列車の進む向きで 4 駅目以降の着時刻と発時刻が 1 分遅くなり、手前の駅と通過・運行なしの駅は変わらない",
        arguments: TrainDirection.allCases
    )
    func shiftArrivalAndLater(direction: TrainDirection) throws {
        var fixture = RouteFixture.make(
            stationCount: 5,
            trains: [.init(direction: direction, times: Self.specs)]
        )
        let orderedStationIDs = fixture.orderedStationIDs(of: direction)

        try fixture.route.shiftTimes(
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            by: 1,
            scope: .timeAndLater(
                .init(
                    stationID: orderedStationIDs[3],
                    kind: .arrival
                )
            )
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

    @Test("4 駅目の発時刻から以降を +1 分ずらした場合、4 駅目の着時刻は変わらず、発時刻とあとの駅の時刻が 1 分遅くなる")
    func shiftDepartureAndLater() throws {
        var fixture = RouteFixture.make(
            stationCount: 5,
            trains: [.init(times: Self.specs)]
        )
        let orderedStationIDs = fixture.orderedStationIDs(of: .down)

        try fixture.route.shiftTimes(
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            by: 1,
            scope: .timeAndLater(
                .init(
                    stationID: orderedStationIDs[3],
                    kind: .departure
                )
            )
        )

        let expected: [StationSpec] = [
            .stop(departure: "10:00"),
            .pass,
            .notOperated,
            .stop(arrival: "10:20", departure: "10:22"),
            .stop(arrival: "10:31"),
        ]
        let expectedTimes = expected.stationTimes
        let actualTimes = fixture.stationTimes(ofTrain: fixture.trainID)
        #expect(actualTimes == expectedTimes)
    }

    @Test(
        "4 駅目の中だけを +1 分ずらした場合、起点の時刻から後の 4 駅目の時刻だけが 1 分遅くなる",
        arguments: [
            (
                StationTime.TimeKind.arrival,
                StationSpec.stop(arrival: "10:21", departure: "10:22")
            ),
            (
                StationTime.TimeKind.departure,
                StationSpec.stop(arrival: "10:20", departure: "10:22")
            ),
        ]
    )
    func shiftTimeAndLaterInStation(
        kind: StationTime.TimeKind,
        expectedStation: StationSpec
    ) throws {
        var fixture = RouteFixture.make(
            stationCount: 5,
            trains: [.init(times: Self.specs)]
        )
        let orderedStationIDs = fixture.orderedStationIDs(of: .down)

        try fixture.route.shiftTimes(
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            by: 1,
            scope: .timeAndLaterInStation(
                .init(
                    stationID: orderedStationIDs[3],
                    kind: kind
                )
            )
        )

        let expected: [StationSpec] = [
            .stop(departure: "10:00"),
            .pass,
            .notOperated,
            expectedStation,
            .stop(arrival: "10:30"),
        ]
        let expectedTimes = expected.stationTimes
        let actualTimes = fixture.stationTimes(ofTrain: fixture.trainID)
        #expect(actualTimes == expectedTimes)
    }
}
