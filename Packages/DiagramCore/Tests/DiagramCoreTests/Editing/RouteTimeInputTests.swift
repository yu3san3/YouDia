import DiagramCore
import Testing

struct RouteTimeInputTests {
    private static func makeRouteFixture(secondStation: StationSpec = .notOperated) -> RouteFixture
    {
        RouteFixture.make(
            stationCount: 2,
            trains: [.init(times: [.stop(departure: "10:58"), secondStation])]
        )
    }

    @Test(
        "時から書いた時刻を入力した場合、手前の駅の時刻によらず、入力した時刻になる",
        arguments: [
            ("1023", TrainTime(hour: 10, minute: 23)),
            ("923", TrainTime(hour: 9, minute: 23)),
            ("9:05", TrainTime(hour: 9, minute: 5)),
        ]
    )
    func enterTimeWithHour(
        text: String,
        expectedTime: TrainTime?
    ) throws {
        var fixture = Self.makeRouteFixture()

        try fixture.route.enterTime(
            text,
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            at: fixture.stationIDs[1],
            kind: .arrival
        )

        let enteredStationTime = fixture.train(with: fixture.trainID).stationTimes[
            fixture.stationIDs[1]
        ]
        #expect(enteredStationTime == .init(handling: .stop, arrival: expectedTime))
    }

    @Test(
        "分だけを入力した場合、手前の駅の時刻から時を補い、手前の時刻より前になるときだけ時を 1 つ進める",
        arguments: [
            ("58", TrainTime(hour: 10, minute: 58)),
            ("59", TrainTime(hour: 10, minute: 59)),
            ("23", TrainTime(hour: 11, minute: 23)),
        ]
    )
    func enterMinutesOnly(
        text: String,
        expectedTime: TrainTime?
    ) throws {
        var fixture = Self.makeRouteFixture()

        try fixture.route.enterTime(
            text,
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            at: fixture.stationIDs[1],
            kind: .arrival
        )

        let enteredStationTime = fixture.train(with: fixture.trainID).stationTimes[
            fixture.stationIDs[1]
        ]
        #expect(enteredStationTime == .init(handling: .stop, arrival: expectedTime))
    }

    @Test(
        "時刻として読めない文字列を入力した場合、エラーになり時刻は変わらない",
        arguments: [
            "60",
            "1060",
            "10230",
            "１０２３",
        ]
    )
    func enterInvalidText(text: String) {
        var fixture = Self.makeRouteFixture()

        #expect(throws: RouteEditingError.invalidTimeInput(text)) {
            try fixture.route.enterTime(
                text,
                ofTrain: fixture.trainID,
                in: fixture.timetableID,
                at: fixture.stationIDs[1],
                kind: .arrival
            )
        }
        let stationTime = fixture.train(with: fixture.trainID).stationTimes[fixture.stationIDs[1]]
        #expect(stationTime == nil)
    }

    @Test("発時刻を分だけで入力した場合、同じ駅の着時刻から時を補う")
    func enterDepartureMinutesOnly() throws {
        var fixture = Self.makeRouteFixture(secondStation: .stop(arrival: "11:50"))

        try fixture.route.enterTime(
            "05",
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            at: fixture.stationIDs[1],
            kind: .departure
        )

        let stationTime = fixture.train(with: fixture.trainID).stationTimes[fixture.stationIDs[1]]
        let expected = StationSpec.stop(arrival: "11:50", departure: "12:05").stationTime
        #expect(stationTime == expected)
    }

    @Test("空文字列を入力した場合、その種類の時刻だけが消える")
    func enterEmptyText() throws {
        var fixture = Self.makeRouteFixture(
            secondStation: .stop(
                arrival: "11:00",
                departure: "11:01"
            )
        )

        try fixture.route.enterTime(
            "",
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            at: fixture.stationIDs[1],
            kind: .arrival
        )

        let stationTime = fixture.train(with: fixture.trainID).stationTimes[fixture.stationIDs[1]]
        #expect(stationTime == StationSpec.stop(departure: "11:01").stationTime)
    }

    @Test("経由なしの駅に時刻を入力した場合、停車になり時刻が入る")
    func enterTimeAtNotGoThroughStation() throws {
        var fixture = Self.makeRouteFixture(secondStation: .notGoThrough)

        try fixture.route.enterTime(
            "1100",
            ofTrain: fixture.trainID,
            in: fixture.timetableID,
            at: fixture.stationIDs[1],
            kind: .arrival
        )

        let stationTime = fixture.train(with: fixture.trainID).stationTimes[fixture.stationIDs[1]]
        let expectedStationTime = StationTime(
            handling: .stop,
            arrival: .init(hour: 11, minute: 0)
        )
        #expect(stationTime == expectedStationTime)
    }

    struct LaterTimeShiftingTests {
        @Test("着時刻を変えた場合、同じ駅の発時刻とあとの駅の時刻が同じだけずれ、手前の駅の時刻は変わらない")
        func changeArrival() throws {
            var fixture = RouteFixture.makeStoppingEverywhere(stationCount: 3)

            try fixture.route.enterTime(
                "1015",
                ofTrain: fixture.trainID,
                in: fixture.timetableID,
                at: fixture.stationIDs[1],
                kind: .arrival
            )

            let expected: [StationSpec] = [
                .stop(arrival: "10:00", departure: "10:01"),
                .stop(arrival: "10:15", departure: "10:16"),
                .stop(arrival: "10:25", departure: "10:26"),
            ]
            #expect(fixture.stationTimes(ofTrain: fixture.trainID) == expected.stationTimes)
        }

        @Test("発時刻を早めた場合、同じ駅の着時刻は変わらず、あとの駅の時刻が同じだけ早まる")
        func changeDepartureEarlier() throws {
            var fixture = RouteFixture.makeStoppingEverywhere(stationCount: 3)

            try fixture.route.enterTime(
                "1008",
                ofTrain: fixture.trainID,
                in: fixture.timetableID,
                at: fixture.stationIDs[1],
                kind: .departure
            )

            let expected: [StationSpec] = [
                .stop(arrival: "10:00", departure: "10:01"),
                .stop(arrival: "10:10", departure: "10:08"),
                .stop(arrival: "10:17", departure: "10:18"),
            ]
            #expect(fixture.stationTimes(ofTrain: fixture.trainID) == expected.stationTimes)
        }

        @Test("空だった時刻に入力した場合、あとの駅の時刻は変わらない")
        func enterIntoEmptyTime() throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [
                    .init(times: [
                        .stop(departure: "10:01"),
                        .stop(arrival: "10:10"),
                        .stop(arrival: "10:20"),
                    ])
                ]
            )

            try fixture.route.enterTime(
                "1015",
                ofTrain: fixture.trainID,
                in: fixture.timetableID,
                at: fixture.stationIDs[1],
                kind: .departure
            )

            let expected: [StationSpec] = [
                .stop(departure: "10:01"),
                .stop(arrival: "10:10", departure: "10:15"),
                .stop(arrival: "10:20"),
            ]
            #expect(fixture.stationTimes(ofTrain: fixture.trainID) == expected.stationTimes)
        }

        @Test("0 時をまたいで時刻を遅らせた場合、あとの駅の時刻も同じだけ遅れる")
        func changeAcrossMidnight() throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [
                    .init(times: [
                        .stop(departure: "23:50"),
                        .stop(arrival: "23:58"),
                        .stop(arrival: "0:05"),
                    ])
                ]
            )

            try fixture.route.enterTime(
                "0002",
                ofTrain: fixture.trainID,
                in: fixture.timetableID,
                at: fixture.stationIDs[1],
                kind: .arrival
            )

            let expected: [StationSpec] = [
                .stop(departure: "23:50"),
                .stop(arrival: "0:02"),
                .stop(arrival: "0:09"),
            ]
            #expect(fixture.stationTimes(ofTrain: fixture.trainID) == expected.stationTimes)
        }

        @Test("秒を持つ時刻を打ち直した場合、あとの駅の時刻は表示上の分の差だけずれる")
        func changeTimeWithSeconds() throws {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [
                    .init(times: [
                        .stop(departure: "10:00"),
                        .notOperated,
                        .stop(arrival: "10:20"),
                    ])
                ]
            )
            let timeWithSeconds = try #require(TrainTime(hour: 10, minute: 10, second: 30))
            let stationID = fixture.stationIDs[1]
            try fixture.route.updateTrain(
                fixture.trainID,
                in: fixture.timetableID
            ) { train in
                train.setTime(
                    timeWithSeconds,
                    of: .arrival,
                    at: stationID
                )
            }

            try fixture.route.enterTime(
                "1015",
                ofTrain: fixture.trainID,
                in: fixture.timetableID,
                at: fixture.stationIDs[1],
                kind: .arrival
            )

            let expected: [StationSpec] = [
                .stop(departure: "10:00"),
                .stop(arrival: "10:15"),
                .stop(arrival: "10:25"),
            ]
            #expect(fixture.stationTimes(ofTrain: fixture.trainID) == expected.stationTimes)
        }
    }
}
