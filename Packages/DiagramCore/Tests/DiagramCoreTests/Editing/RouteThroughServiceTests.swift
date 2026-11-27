import DiagramCore
import Testing

struct RouteThroughServiceTests {
    private static let bothTimesSpecs: [StationSpec] = [
        .stop(departure: "10:00"),
        .stop(arrival: "10:05", departure: "10:07"),
        .stop(arrival: "10:12"),
    ]

    struct SplitAndJoinTests {
        @Test("着時刻と発時刻の両方を持つ駅で分断した場合、前の列車は分断駅の着時刻で終わり、新しい列車は分断駅の発時刻から始まる")
        func splitAtStationWithBothTimes() throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [.init(times: RouteThroughServiceTests.bothTimesSpecs)]
            )
            let originalTrainID = fixture.trainID

            let secondTrainID = try fixture.route.splitTrain(
                originalTrainID,
                in: fixture.timetableID,
                at: fixture.stationIDs[1]
            )

            let splitTrains = fixture.route.timetables[0].downTrains
            let expectedFirstTimes: [StationSpec] = [
                .stop(departure: "10:00"), .stop(arrival: "10:05"), .notOperated,
            ]
            let expectedSecondTimes: [StationSpec] = [
                .notOperated, .stop(departure: "10:07"), .stop(arrival: "10:12"),
            ]
            let expectedFirst = expectedFirstTimes.stationTimes
            let expectedSecond = expectedSecondTimes.stationTimes
            #expect(splitTrains.map(\.id) == [originalTrainID, secondTrainID])
            #expect(fixture.stationTimes(ofTrain: originalTrainID) == expectedFirst)
            #expect(fixture.stationTimes(ofTrain: secondTrainID) == expectedSecond)
        }

        @Test("着時刻と発時刻の両方を持つ駅で分断した後に直通化した場合、分断する前と同じ時刻の 1 本の列車に戻る")
        func splitAndJoinAtStationWithBothTimes() throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [.init(times: RouteThroughServiceTests.bothTimesSpecs)]
            )
            let originalTrain = fixture.train(with: fixture.trainID)
            let stationID = fixture.stationIDs[1]

            try fixture.route.splitTrain(
                originalTrain.id,
                in: fixture.timetableID,
                at: stationID
            )
            try fixture.route.joinTrain(
                originalTrain.id,
                in: fixture.timetableID,
                at: stationID
            )

            let joinedTrains = fixture.route.timetables[0].downTrains
            #expect(joinedTrains == [originalTrain])
        }
    }

    struct JoinPartnerTests {
        struct Case: Sendable {
            var partnerDeparture: String
            var partnerTrainTypeIndex: Int
            var isJoined: Bool
        }

        private static func makeRouteFixture(
            partners: [TrainSpec]
        ) -> RouteFixture {
            RouteFixture.make(
                stationCount: 3,
                trainTypeNames: ["普通", "快速"],
                trains: [
                    .init(
                        times: [.stop(departure: "10:00"), .stop(arrival: "10:10")]
                    )
                ] + partners
            )
        }

        @Test(
            "直通化の相手の列車は、同じ種別で、発時刻が着時刻から 12 時間以内なら選ばれ、12 時間ちょうども含む",
            arguments: [
                Case(partnerDeparture: "10:20", partnerTrainTypeIndex: 0, isJoined: true),
                Case(partnerDeparture: "22:10", partnerTrainTypeIndex: 0, isJoined: true),
                Case(partnerDeparture: "22:11", partnerTrainTypeIndex: 0, isJoined: false),
                Case(partnerDeparture: "10:20", partnerTrainTypeIndex: 1, isJoined: false),
            ]
        )
        func joinPartnerSelection(testCase: Case) throws {
            var fixture = Self.makeRouteFixture(partners: [
                .init(
                    trainTypeIndex: testCase.partnerTrainTypeIndex,
                    times: [
                        .notOperated, .stop(departure: testCase.partnerDeparture),
                        .stop(arrival: "23:50"),
                    ]
                )
            ])
            let stationID = fixture.stationIDs[1]

            let result = Result {
                try fixture.route.joinTrain(
                    fixture.trainID,
                    in: fixture.timetableID,
                    at: stationID
                )
            }

            let trainCount = fixture.route.timetables[0].downTrains.count
            switch result {
            case .success:
                #expect(testCase.isJoined)
                #expect(trainCount == 1)
            case let .failure(error):
                #expect(!testCase.isJoined)
                #expect(error as? RouteEditingError == .cannotJoinTrain)
                #expect(trainCount == 2)
            }
        }

        @Test("直通化の相手の列車が、その駅を始発としない場合、エラーになる")
        func joinPartnerWithDifferentOrigin() {
            var fixture = Self.makeRouteFixture(partners: [
                .init(times: [.notOperated, .notOperated, .stop(departure: "10:20")])
            ])
            let stationID = fixture.stationIDs[1]

            #expect(throws: RouteEditingError.cannotJoinTrain) {
                try fixture.route.joinTrain(
                    fixture.trainID,
                    in: fixture.timetableID,
                    at: stationID
                )
            }
        }

        @Test("条件に合う列車が複数ある場合、時刻表で最も左の列車を相手にして消す")
        func joinLeftmostPartner() throws {
            var fixture = Self.makeRouteFixture(partners: [
                .init(
                    trainTypeIndex: 1,
                    times: [.notOperated, .stop(departure: "10:15"), .stop(arrival: "10:50")]
                ),
                .init(times: [.notOperated, .stop(departure: "10:20"), .stop(arrival: "10:51")]),
                .init(times: [.notOperated, .stop(departure: "10:30"), .stop(arrival: "10:52")]),
            ])
            let stationID = fixture.stationIDs[1]

            try fixture.route.joinTrain(fixture.trainID, in: fixture.timetableID, at: stationID)

            let remainingIDs = fixture.route.timetables[0].downTrains.map(\.id)
            let joinedTimes = fixture.stationTimes(ofTrain: fixture.trainID)
            let expected: [StationSpec] = [
                .stop(departure: "10:00"),
                .stop(arrival: "10:10", departure: "10:20"),
                .stop(arrival: "10:51"),
            ]
            let expectedTimes = expected.stationTimes
            #expect(
                remainingIDs == [fixture.trainIDs[0], fixture.trainIDs[1], fixture.trainIDs[3]]
            )
            #expect(joinedTimes == expectedTimes)
        }

        @Test("直通化の相手の列車が直通駅より手前に記録を持つ場合、元の列車の手前の駅の時刻は変わらない")
        func joinKeepsEarlierStationTimes() throws {
            var fixture = Self.makeRouteFixture(partners: [
                .init(
                    times: [
                        .notGoThrough,
                        .stop(departure: "10:20"),
                        .stop(arrival: "10:30"),
                    ]
                )
            ])
            let stationID = fixture.stationIDs[1]

            try fixture.route.joinTrain(
                fixture.trainID,
                in: fixture.timetableID,
                at: stationID
            )

            let joinedTimes = fixture.stationTimes(ofTrain: fixture.trainID)
            let expected: [StationSpec] = [
                .stop(departure: "10:00"),
                .stop(
                    arrival: "10:10",
                    departure: "10:20"
                ),
                .stop(arrival: "10:30"),
            ]
            let expectedTimes = expected.stationTimes
            #expect(joinedTimes == expectedTimes)
        }
    }

    struct SplitRefusalTests {
        @Test(
            "始発駅・終着駅・時刻の無い駅で分断しようとした場合、エラーになり列車は変わらない",
            arguments: [
                0,
                2,
                3,
                4,
            ]
        )
        func splitRefused(stationIndex: Int) {
            var fixture = RouteFixture.make(
                stationCount: 5,
                trains: [
                    .init(times: [
                        .stop(departure: "10:00"),
                        .stop(arrival: "10:10", departure: "10:11"),
                        .pass,
                        .stop(),
                        .stop(arrival: "10:40"),
                    ])
                ]
            )
            let beforeTrains = fixture.route.timetables[0].downTrains
            let stationID = fixture.stationIDs[stationIndex]

            #expect(throws: RouteEditingError.cannotSplitTrain) {
                try fixture.route.splitTrain(
                    fixture.trainID,
                    in: fixture.timetableID,
                    at: stationID
                )
            }
            #expect(fixture.route.timetables[0].downTrains == beforeTrains)
        }
    }
}
