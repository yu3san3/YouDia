import DiagramCore
import Testing

struct RouteStationTimeEditingTests {
    struct ClearTimeTests {
        struct Case: Sendable {
            var before: StationSpec
            var kind: StationTime.TimeKind
            var after: StationSpec
        }

        @Test(
            "時刻を消した場合、停車で消す時刻があれば、その時刻だけが消える。無ければ運行なしになる",
            arguments: [
                Case(
                    before: .stop(arrival: "10:10", departure: "10:11"),
                    kind: .arrival,
                    after: .stop(departure: "10:11")
                ),
                Case(
                    before: .stop(departure: "10:11"),
                    kind: .arrival,
                    after: .notOperated
                ),
                Case(
                    before: .pass,
                    kind: .departure,
                    after: .notOperated
                ),
            ]
        )
        func clearTime(testCase: Case) throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [.init(times: [.stop(departure: "10:00"), testCase.before, .stop()])]
            )
            let stationID = fixture.stationIDs[1]

            try fixture.route.clearTime(
                ofTrain: fixture.trainID,
                in: fixture.timetableID,
                at: stationID,
                kind: testCase.kind
            )

            let actualTime = fixture.train(with: fixture.trainID).stationTimes[stationID]
            #expect(actualTime == testCase.after.stationTime)
        }
    }

    struct SetHandlingTests {
        struct Case: Sendable {
            var handling: StationHandling
            var after: StationSpec
        }

        @Test(
            "駅扱を変えた場合、通過・経由なし・運行なしにすると時刻が消え、停車のままなら時刻が残る",
            arguments: [
                Case(handling: .pass, after: .pass),
                Case(handling: .notGoThrough, after: .notGoThrough),
                Case(handling: .notOperated, after: .notOperated),
                Case(handling: .stop, after: .stop(arrival: "10:10", departure: "10:11")),
            ]
        )
        func setHandling(testCase: Case) throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [
                    .init(times: [
                        .stop(departure: "10:00"), .stop(arrival: "10:10", departure: "10:11"),
                        .stop(arrival: "10:20"),
                    ])
                ]
            )
            let stationID = fixture.stationIDs[1]

            try fixture.route.setHandling(
                testCase.handling,
                ofTrains: [fixture.trainID],
                in: fixture.timetableID,
                at: stationID
            )

            let actualTime = fixture.train(with: fixture.trainID).stationTimes[stationID]
            #expect(actualTime == testCase.after.stationTime)
        }
    }

    struct OriginAndTerminalTests {
        private static let specs: [StationSpec] = [
            .stop(departure: "10:00"),
            .stop(arrival: "10:10", departure: "10:11"),
            .stop(arrival: "10:20", departure: "10:21"),
            .stop(arrival: "10:30"),
        ]

        @Test(
            "始発駅に指定した場合、列車の進む向きでその駅より手前の駅が運行なしになる",
            arguments: TrainDirection.allCases
        )
        func setOrigin(direction: TrainDirection) throws {
            var fixture = RouteFixture.make(trains: [.init(direction: direction, times: Self.specs)]
            )
            let orderedStationIDs = fixture.orderedStationIDs(of: direction)

            try fixture.route.setOrigin(
                ofTrains: [fixture.trainID],
                in: fixture.timetableID,
                at: orderedStationIDs[2]
            )

            let expected: [StationSpec] = [
                .notOperated, .notOperated, Self.specs[2], Self.specs[3],
            ]
            let expectedTimes = expected.stationTimes
            let actualTimes = fixture.stationTimes(ofTrain: fixture.trainID)
            #expect(actualTimes == expectedTimes)
        }

        @Test(
            "終着駅に指定した場合、列車の進む向きでその駅より後の駅が運行なしになる",
            arguments: TrainDirection.allCases
        )
        func setTerminal(direction: TrainDirection) throws {
            var fixture = RouteFixture.make(trains: [.init(direction: direction, times: Self.specs)]
            )
            let orderedStationIDs = fixture.orderedStationIDs(of: direction)

            try fixture.route.setTerminal(
                ofTrains: [fixture.trainID],
                in: fixture.timetableID,
                at: orderedStationIDs[1]
            )

            let expected: [StationSpec] = [
                Self.specs[0], Self.specs[1], .notOperated, .notOperated,
            ]
            let expectedTimes = expected.stationTimes
            let actualTimes = fixture.stationTimes(ofTrain: fixture.trainID)
            #expect(actualTimes == expectedTimes)
        }
    }
}
