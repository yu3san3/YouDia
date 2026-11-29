import DiagramCore
import Testing

struct RouteStationTimeShiftingTests {
    private static let specs: [StationSpec] = [
        .stop(departure: "10:00"),
        .stop(arrival: "10:10", departure: "10:11"),
        .pass,
        .stop(arrival: "10:30"),
    ]

    @Test(
        "駅時刻を挿入した場合、その駅は空欄になり、以降の駅時刻が列車の進む向きに 1 駅ずつずれ、終着側にあふれた時刻が消える",
        arguments: TrainDirection.allCases
    )
    func insertStationTime(direction: TrainDirection) throws {
        var fixture = RouteFixture.make(trains: [.init(direction: direction, times: Self.specs)])
        let orderedStationIDs = fixture.orderedStationIDs(of: direction)

        try fixture.route.insertStationTime(
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            at: orderedStationIDs[1]
        )

        let expected: [StationSpec] = [
            .stop(departure: "10:00"),
            .notOperated,
            .stop(arrival: "10:10", departure: "10:11"),
            .pass,
        ]
        let expectedTimes = expected.stationTimes
        let actualTimes = fixture.stationTimes(ofTrain: fixture.trainID)
        #expect(actualTimes == expectedTimes)
    }

    @Test(
        "駅時刻を削除した場合、以降の駅時刻が列車の進む向きと逆に 1 駅ずつずれ、終着駅は空欄になる",
        arguments: TrainDirection.allCases
    )
    func deleteStationTime(direction: TrainDirection) throws {
        var fixture = RouteFixture.make(trains: [.init(direction: direction, times: Self.specs)])
        let orderedStationIDs = fixture.orderedStationIDs(of: direction)

        try fixture.route.deleteStationTime(
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            at: orderedStationIDs[1]
        )

        let expected: [StationSpec] = [
            .stop(departure: "10:00"),
            .pass,
            .stop(arrival: "10:30"),
            .notOperated,
        ]
        let expectedTimes = expected.stationTimes
        let actualTimes = fixture.stationTimes(ofTrain: fixture.trainID)
        #expect(actualTimes == expectedTimes)
    }

    struct MoveTimesToShownKindTests {
        struct Case: Sendable {
            var format: Station.TimeFormat
            var direction: TrainDirection
            var stationIndex: Int
            var before: StationSpec
            var after: StationSpec
        }

        @Test(
            "駅の時刻形式が出さない側の時刻だけを持つ場合、出す側の時刻へ移る",
            arguments: [
                Case(
                    format: .departure,
                    direction: .down,
                    stationIndex: 1,
                    before: .stop(arrival: "10:05"),
                    after: .stop(departure: "10:05")
                ),
                Case(
                    format: .arrivalForDown,
                    direction: .down,
                    stationIndex: 1,
                    before: .stop(departure: "10:05"),
                    after: .stop(arrival: "10:05")
                ),
                Case(
                    format: .arrivalForDown,
                    direction: .up,
                    stationIndex: 1,
                    before: .stop(arrival: "10:05"),
                    after: .stop(departure: "10:05")
                ),
                Case(
                    format: .arrivalForUp,
                    direction: .up,
                    stationIndex: 1,
                    before: .stop(departure: "10:05"),
                    after: .stop(arrival: "10:05")
                ),
                Case(
                    format: .arrivalForUp,
                    direction: .down,
                    stationIndex: 1,
                    before: .stop(arrival: "10:05"),
                    after: .stop(departure: "10:05")
                ),
                Case(
                    format: .arrivalAndDeparture,
                    direction: .down,
                    stationIndex: 2,
                    before: .stop(departure: "10:05"),
                    after: .stop(arrival: "10:05")
                ),
                Case(
                    format: .arrivalAndDeparture,
                    direction: .down,
                    stationIndex: 0,
                    before: .stop(arrival: "10:05"),
                    after: .stop(departure: "10:05")
                ),
            ]
        )
        func moveToShownKind(testCase: Case) throws {
            var times = [StationSpec](
                repeating: .stop(arrival: "10:00", departure: "10:01"),
                count: 3
            )
            times[testCase.stationIndex] = testCase.before
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [.init(direction: testCase.direction, times: times)]
            )
            let stationID = fixture.orderedStationIDs(of: testCase.direction)[testCase.stationIndex]
            try fixture.route.updateStation(stationID) { $0.timeFormat = testCase.format }

            try fixture.route.moveTimesToShownKind(at: stationID)

            let actualTime = fixture.train(with: fixture.trainID).stationTimes[stationID]
            #expect(actualTime == testCase.after.stationTime)
        }

        @Test(
            "着時刻と発時刻の両方を出す形式で始発・終着でない駅の場合、時刻は移らない"
        )
        func keepTimesAtMiddleStationOfArrivalAndDeparture() throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [
                    .init(
                        times: [
                            .stop(departure: "10:00"), .stop(departure: "10:05"),
                            .stop(arrival: "10:10"),
                        ]
                    )
                ]
            )
            let middleStationID = fixture.stationIDs[1]
            try fixture.route.updateStation(middleStationID) {
                $0.timeFormat = .arrivalAndDeparture
            }

            try fixture.route.moveTimesToShownKind(at: middleStationID)

            let actualTime = fixture.train(with: fixture.trainID).stationTimes[middleStationID]
            #expect(actualTime == StationSpec.stop(departure: "10:05").stationTime)
        }

        @Test("出す側の時刻を持つ場合、時刻は移らない")
        func keepTimesWhenShownKindHasTime() throws {
            var fixture = RouteFixture.makeStoppingEverywhere(stationCount: 3)
            let stationID = fixture.stationIDs[1]
            let beforeTime = fixture.train(with: fixture.trainID).stationTimes[stationID]

            try fixture.route.moveTimesToShownKind(at: stationID)

            let actualTime = fixture.train(with: fixture.trainID).stationTimes[stationID]
            #expect(actualTime == beforeTime)
        }
    }
}
