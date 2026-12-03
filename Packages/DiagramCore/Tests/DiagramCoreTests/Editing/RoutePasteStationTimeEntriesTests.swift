import DiagramCore
import Testing

struct RoutePasteStationTimeEntriesTests {
    struct Case: Sendable {
        var entries: [StationTime.TimeKind: StationTimeEntry]
        var after: StationTime?
    }

    @Test(
        "発だけに貼った場合、停車なら着の時刻が残り、通過・経由なしなら着の時刻が消え、運行なしなら駅の時刻ごと消える",
        arguments: [
            Case(
                entries: [.departure: .stop(time("12:00"))],
                after: .init(
                    handling: .stop,
                    arrival: time("10:10"),
                    departure: time("12:00")
                )
            ),
            Case(
                entries: [.departure: .pass(nil)],
                after: .init(handling: .pass)
            ),
            Case(
                entries: [.departure: .notGoThrough],
                after: .init(handling: .notGoThrough)
            ),
            Case(
                entries: [.departure: .notOperated],
                after: nil
            ),
        ]
    )
    func pasteOneKind(testCase: Case) throws {
        try assertPaste(testCase)
    }

    @Test(
        "着と発の両方に貼った場合、駅扱いが着の駅扱いになり、運行なし・経由なし以外なら両方の時刻が入る",
        arguments: [
            Case(
                entries: [.arrival: .pass(time("11:00")), .departure: .pass(time("11:30"))],
                after: .init(
                    handling: .pass,
                    arrival: time("11:00"),
                    departure: time("11:30")
                )
            ),
            Case(
                entries: [.arrival: .pass(nil), .departure: .stop(time("12:00"))],
                after: .init(
                    handling: .pass,
                    departure: time("12:00")
                )
            ),
            Case(
                entries: [.arrival: .notGoThrough, .departure: .stop(time("12:00"))],
                after: .init(handling: .notGoThrough)
            ),
            Case(
                entries: [.arrival: .notOperated, .departure: .stop(time("12:00"))],
                after: nil
            ),
        ]
    )
    func pasteBothKinds(testCase: Case) throws {
        try assertPaste(testCase)
    }

    private func assertPaste(_ testCase: Case) throws {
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
        let entries = Dictionary(
            uniqueKeysWithValues: testCase.entries.map { kind, entry in
                let reference = StationTimeReference(
                    stationID: stationID,
                    kind: kind
                )
                return (reference, entry)
            }
        )

        try fixture.route.pasteStationTimeEntries(
            [fixture.trainID: entries],
            in: fixture.timetableID
        )

        let actualTime = fixture.train(with: fixture.trainID).stationTimes[stationID]
        #expect(actualTime == testCase.after)
    }
}
