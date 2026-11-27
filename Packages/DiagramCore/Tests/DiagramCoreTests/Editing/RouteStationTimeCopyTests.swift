import DiagramCore
import Testing

struct RouteStationTimeCopyTests {
    @Test(
        "時刻を複写した場合、元の時刻がある列車は minutes 分ずらして書き、元の時刻が無い列車は変わらない",
        arguments: [
            (
                StationSpec.stop(departure: "10:00"),
                StationSpec.stop(
                    arrival: "10:05",
                    departure: "10:00"
                )
            ),
            (StationSpec.notOperated, StationSpec.notOperated),
        ]
    )
    func copyTimes(
        sourceSpec: StationSpec,
        expectedSpec: StationSpec
    ) throws {
        var fixture = RouteFixture.make(
            stationCount: 2,
            trains: [.init(times: [sourceSpec])]
        )

        try fixture.route.copyTimes(
            ofTrains: [fixture.trainID],
            in: fixture.timetableID,
            from: .init(stationID: fixture.stationIDs[0], kind: .departure),
            to: .init(stationID: fixture.stationIDs[0], kind: .arrival),
            addingMinutes: 5
        )

        let expected = [expectedSpec].stationTimes
        let stationTimes = fixture.stationTimes(ofTrain: fixture.trainID)
        #expect(Array(stationTimes.prefix(1)) == expected)
    }
}
