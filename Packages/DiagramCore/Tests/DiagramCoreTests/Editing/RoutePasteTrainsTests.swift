import DiagramCore
import Testing

struct RoutePasteTrainsTests {
    private static func makeRouteFixture() -> RouteFixture {
        RouteFixture.make(
            trainTypeNames: ["普通", "快速"],
            trains: [
                .init(
                    trainTypeIndex: 1,
                    times: [
                        .stop(departure: "10:00"), .stop(arrival: "10:10", departure: "10:11"),
                        .pass, .stop(arrival: "10:30"),
                    ]
                )
            ]
        )
    }

    @Test("別の路線の列車を貼り付けた場合、駅名が同じ駅の時刻を移し、対応する駅の無い時刻は捨てる")
    func pasteFromOtherRoute() throws {
        var fixture = Self.makeRouteFixture()
        let sourceStations = [Station(name: "駅1"), Station(name: "駅0"), Station(name: "他")]
        let sourceTrain = Train(
            direction: .down,
            trainTypeID: fixture.route.trainTypes[0].id,
            stationTimes: [
                sourceStations[0].id: StationSpec.stop(arrival: "10:10").stationTime!,
                sourceStations[1].id: StationSpec.stop(departure: "10:00").stationTime!,
                sourceStations[2].id: StationSpec.stop(departure: "10:30").stationTime!,
            ]
        )

        let pastedIDs = try fixture.route.pasteTrains(
            [sourceTrain],
            copiedFrom: sourceStations,
            direction: .down,
            at: 0,
            in: fixture.timetableID,
            shiftMinutes: 0
        )

        let pastedTrain = fixture.train(with: pastedIDs[0])
        let expectedTimes: [StationSpec] = [
            .stop(departure: "10:00"), .stop(arrival: "10:10"), .notOperated, .notOperated,
        ]
        let expected = expectedTimes.stationTimes
        #expect(fixture.stationTimes(ofTrain: pastedIDs[0]) == expected)
        #expect(pastedTrain.stationTimes.count == 2)
        #expect(fixture.route.timetables[0].downTrains.first?.id == pastedIDs[0])
    }

    @Test("同じ駅名が複数ある路線へ貼り付けた場合、出現の順番どうしで対応させ、起点と終点の時刻が両方残る")
    func pasteToRouteWithDuplicateStationNames() throws {
        let trainType = TrainType(name: "普通")
        let timetable = Timetable(name: "平日")
        var route = Route(
            stations: [Station(name: "環"), Station(name: "中"), Station(name: "環")],
            trainTypes: [trainType],
            timetables: [timetable]
        )
        let sourceStations = [Station(name: "環"), Station(name: "中"), Station(name: "環")]
        let sourceTrain = Train(
            direction: .down,
            trainTypeID: trainType.id,
            stationTimes: [
                sourceStations[0].id: StationSpec.stop(departure: "10:00").stationTime!,
                sourceStations[2].id: StationSpec.stop(arrival: "10:20").stationTime!,
            ]
        )

        let pastedIDs = try route.pasteTrains(
            [sourceTrain],
            copiedFrom: sourceStations,
            direction: .down,
            at: 0,
            in: timetable.id,
            shiftMinutes: 0
        )

        let pastedTrain = try #require(route.timetables[0].train(with: pastedIDs[0]))
        let expectedOrigin = StationSpec.stop(departure: "10:00").stationTime
        let expectedTerminal = StationSpec.stop(arrival: "10:20").stationTime
        #expect(pastedTrain.stationTimes[route.stations[0].id] == expectedOrigin)
        #expect(pastedTrain.stationTimes[route.stations[2].id] == expectedTerminal)
    }

    @Test("貼り付ける列車の種別が路線に無い場合、先頭の種別になる")
    func pasteTrainWithUnknownTrainType() throws {
        var fixture = Self.makeRouteFixture()
        let sourceTrain = Train(direction: .down, trainTypeID: TrainType(name: "別の路線の種別").id)

        let pastedIDs = try fixture.route.pasteTrains(
            [sourceTrain],
            copiedFrom: [],
            direction: .down,
            at: 0,
            in: fixture.timetableID,
            shiftMinutes: 0
        )

        let pastedTrainTypeID = fixture.train(with: pastedIDs[0]).trainTypeID
        #expect(pastedTrainTypeID == fixture.route.trainTypes[0].id)
    }

    @Test("貼り付ける列車の種別が路線にある場合、その種別のままになる")
    func pasteTrainWithKnownTrainType() throws {
        var fixture = Self.makeRouteFixture()
        let sourceTrain = fixture.train(with: fixture.trainID)

        let pastedIDs = try fixture.route.pasteTrains(
            [sourceTrain],
            copiedFrom: fixture.route.stations,
            direction: .down,
            at: 1,
            in: fixture.timetableID,
            shiftMinutes: 0
        )

        let pastedTrainTypeID = fixture.train(with: pastedIDs[0]).trainTypeID
        #expect(pastedTrainTypeID == fixture.route.trainTypes[1].id)
    }

    @Test("時刻をずらして貼り付けた場合、着時刻と発時刻が shiftMinutes 分ずれ、通過の駅は変わらない")
    func pasteWithShiftMinutes() throws {
        var fixture = Self.makeRouteFixture()
        let sourceTrain = fixture.train(with: fixture.trainID)

        let pastedIDs = try fixture.route.pasteTrains(
            [sourceTrain],
            copiedFrom: fixture.route.stations,
            direction: .down,
            at: 1,
            in: fixture.timetableID,
            shiftMinutes: 5
        )

        let expectedTimes: [StationSpec] = [
            .stop(departure: "10:05"), .stop(arrival: "10:15", departure: "10:16"),
            .pass, .stop(arrival: "10:35"),
        ]
        let expected = expectedTimes.stationTimes
        #expect(fixture.stationTimes(ofTrain: pastedIDs[0]) == expected)
    }
}
