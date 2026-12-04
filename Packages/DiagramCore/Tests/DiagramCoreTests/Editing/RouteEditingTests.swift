import DiagramCore
import Testing

struct RouteEditingTests {
    struct ShiftTimesTests {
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

    struct RemoveTrainTypeTests {
        @Test("列車が使っている種別を削除しようとした場合、エラーになり種別は残る")
        func removeTrainTypeInUse() throws {
            var fixture = RouteFixture.make(
                trainTypeNames: ["普通", "快速"],
                trains: [.init(times: [])]
            )
            let usedTrainTypeID = fixture.route.trainTypes[0].id

            #expect(throws: RouteEditingError.trainTypeInUse) {
                try fixture.route.removeTrainType(usedTrainTypeID)
            }
            #expect(fixture.route.trainTypes.count == 2)
        }

        @Test("最後の 1 つの種別を削除しようとした場合、エラーになり種別は残る")
        func removeLastTrainType() {
            let trainType = TrainType(name: "普通")
            var route = Route(trainTypes: [trainType])

            #expect(throws: RouteEditingError.lastTrainType) {
                try route.removeTrainType(trainType.id)
            }
            #expect(route.trainTypes.count == 1)
        }
    }

    struct RemoveTimetableTests {
        @Test("最後の 1 つのダイヤを削除しようとした場合、エラーになりダイヤは残る")
        func removeLastTimetable() {
            let timetable = Timetable(name: "平日")
            var route = Route(timetables: [timetable])

            #expect(throws: RouteEditingError.lastTimetable) {
                try route.removeTimetable(timetable.id)
            }
            #expect(route.timetables.count == 1)
        }
    }

    struct InsertStationTests {
        @Test(
            "駅を挿入した場合、挿入した駅の扱いが、前後の駅の扱いに応じて通過・経由なし・運行なしになる",
            arguments: [
                (
                    StationSpec.stop(departure: "10:00"),
                    StationSpec.stop(arrival: "10:10"),
                    StationSpec.pass
                ),
                (.pass, .notGoThrough, .notGoThrough),
                (.stop(departure: "10:00"), .notOperated, .notOperated),
            ]
        )
        func insertStationBetween(
            previous: StationSpec,
            next: StationSpec,
            expected: StationSpec
        ) {
            var fixture = RouteFixture.make(
                stationCount: 2,
                trains: [.init(times: [previous, next])]
            )
            let station = Station(name: "新駅")

            fixture.route.insertStation(
                station,
                at: 1
            )

            let insertedTime = fixture.train(with: fixture.trainID).stationTimes[station.id]
            #expect(insertedTime == expected.stationTime)
        }

        @Test("終点の外側に駅を挿入した場合、挿入した駅が運行なしになる")
        func insertStationAtEnd() {
            var fixture = RouteFixture.makeStoppingEverywhere(stationCount: 2)
            let station = Station(name: "新駅")

            fixture.route.insertStation(
                station,
                at: 2
            )

            let insertedTime = fixture.train(with: fixture.trainID).stationTimes[station.id]
            #expect(insertedTime == nil)
        }
    }

    struct RemoveStationTests {
        @Test("駅を削除した場合、全列車のその駅の時刻も消え、ほかの駅の時刻は残る")
        func removeStation() {
            var fixture = RouteFixture.makeStoppingEverywhere()
            let removedStationID = fixture.stationIDs[1]
            let remainingTimes = fixture.stationTimes(ofTrain: fixture.trainID)

            fixture.route.removeStations([removedStationID])

            let stationNames = fixture.route.stations.map(\.name)
            let removedTime = fixture.train(with: fixture.trainID).stationTimes[removedStationID]
            let afterTimes = fixture.stationTimes(ofTrain: fixture.trainID)
            #expect(stationNames == ["駅0", "駅2", "駅3"])
            #expect(removedTime == nil)
            #expect(afterTimes == [remainingTimes[0], remainingTimes[2], remainingTimes[3]])
        }
    }

    struct MoveElementsTests {
        @Test(
            "駅を選んで動かした場合、選んだ駅が 1 つの塊として offset だけ移る",
            arguments: [
                ([1], -1, ["駅1", "駅0", "駅2", "駅3"]),
                ([1], 1, ["駅0", "駅2", "駅1", "駅3"]),
                ([0, 1], 1, ["駅2", "駅0", "駅1", "駅3"]),
                ([0, 2], 1, ["駅1", "駅3", "駅0", "駅2"]),
            ]
        )
        func moveStations(
            selectedIndices: [Int],
            offset: Int,
            expectedNames: [String]
        ) {
            var fixture = RouteFixture.make(trains: [])
            let selectedIDs = Set(selectedIndices.map { fixture.stationIDs[$0] })

            fixture.route.moveStations(selectedIDs, by: offset)

            #expect(fixture.route.stations.map(\.name) == expectedNames)
        }

        @Test(
            "駅を端の外へ動かそうとした場合、並びは変わらない",
            arguments: [
                ([0], -1),
                ([3], 1),
                ([0, 1], -1),
                ([2, 3], 1),
            ]
        )
        func moveStationsBeyondEdge(
            selectedIndices: [Int],
            offset: Int
        ) {
            var fixture = RouteFixture.make(trains: [])
            let selectedIDs = Set(selectedIndices.map { fixture.stationIDs[$0] })

            fixture.route.moveStations(selectedIDs, by: offset)

            #expect(fixture.route.stations.map(\.name) == ["駅0", "駅1", "駅2", "駅3"])
        }

        @Test(
            "下り列車を選んで位置を指定して動かした場合、選んだ列車が元の順のまま、移す前の並びで指定した位置へ移り、上り列車は動かない",
            arguments: [
                ([3], 0, ["3", "0", "1", "2"]),
                ([0], 4, ["1", "2", "3", "0"]),
                ([0, 2], 4, ["1", "3", "0", "2"]),
                ([0, 3], 2, ["1", "0", "3", "2"]),
            ]
        )
        func moveTrains(
            selectedIndices: [Int],
            destination: Int,
            expectedNumbers: [String]
        ) throws {
            let downTrains: [TrainSpec] = (0..<4).map { .init(number: "\($0)", times: []) }
            let upTrains: [TrainSpec] = ["上0", "上1"].map {
                .init(direction: .up, number: $0, times: [])
            }
            var fixture = RouteFixture.make(trains: downTrains + upTrains)
            let selectedIDs = Set(selectedIndices.map { fixture.trainIDs[$0] })

            try fixture.route.moveTrains(
                selectedIDs,
                direction: .down,
                toOffset: destination,
                in: fixture.timetableID
            )

            let downNumbers = fixture.route.timetables[0].downTrains.map(\.number)
            let upNumbers = fixture.route.timetables[0].upTrains.map(\.number)
            #expect(downNumbers == expectedNumbers)
            #expect(upNumbers == ["上0", "上1"])
        }
    }

    struct ReverseStationsTests {
        private static func makeRouteFixture() throws -> RouteFixture {
            var fixture = RouteFixture.make(
                stationCount: 3,
                trains: [
                    .init(
                        direction: .down,
                        times: [.stop(departure: "10:00"), .pass, .stop(arrival: "10:20")]
                    ),
                    .init(
                        direction: .up,
                        times: [.stop(departure: "11:00"), .pass, .stop(arrival: "11:20")]
                    ),
                ]
            )
            try fixture.route.updateStation(fixture.stationIDs[0]) {
                $0.timeFormat = .arrivalForDown
                $0.downTrainInfoDisplay = .never
            }
            try fixture.route.updateStation(fixture.stationIDs[2]) {
                $0.timeFormat = .arrivalForUp
            }
            return fixture
        }

        @Test("駅の順序を逆にした場合、駅名の並びが逆になり、下り・上り別の時刻形式と列車情報の表示が入れ替わる")
        func reverseStationAttributes() throws {
            var fixture = try Self.makeRouteFixture()

            fixture.route.reverseStations()

            let stations = fixture.route.stations
            #expect(stations.map(\.name) == ["駅2", "駅1", "駅0"])
            #expect(stations.map(\.timeFormat) == [.arrivalForDown, .departure, .arrivalForUp])
            #expect(stations[2].downTrainInfoDisplay == .anytime)
            #expect(stations[2].upTrainInfoDisplay == .never)
        }

        @Test("駅の順序を逆にした場合、下り列車と上り列車が入れ替わり、列車の時刻は変わらない")
        func reverseTrainDirections() throws {
            var fixture = try Self.makeRouteFixture()
            let downTrainID = fixture.trainIDs[0]
            let upTrainID = fixture.trainIDs[1]
            let downTrainTimes = fixture.train(with: downTrainID).stationTimes

            fixture.route.reverseStations()

            let timetable = fixture.route.timetables[0]
            let reversedDownTrain = timetable.upTrains[0]
            #expect(timetable.downTrains.map(\.id) == [upTrainID])
            #expect(timetable.upTrains.map(\.id) == [downTrainID])
            #expect(timetable.downTrains[0].direction == .down)
            #expect(reversedDownTrain.direction == .up)
            #expect(reversedDownTrain.stationTimes == downTrainTimes)
        }
    }
}
