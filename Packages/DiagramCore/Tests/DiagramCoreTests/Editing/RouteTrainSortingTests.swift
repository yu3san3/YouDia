import DiagramCore
import Testing

struct RouteTrainSortingTests {
    @Test("駅扱で並べ替えた場合、停車・通過・運行なしの順になり、停車の中では時刻の無い列車が前で、残りは起点時刻からの経過時間の順になる")
    func sortByHandling() throws {
        var fixture = RouteFixture.make(
            stationCount: 3,
            diagramStartTime: time("4:00"),
            trains: [
                .init(number: "運行なし", times: []),
                .init(number: "通過", times: [.notOperated, .pass]),
                .init(number: "0時発", times: [.notOperated, .stop(departure: "0:05")]),
                .init(number: "5時発", times: [.notOperated, .stop(departure: "5:00")]),
                .init(number: "時刻なし", times: [.notOperated, .stop()]),
            ]
        )

        try fixture.route.sortTrainsByHandling(
            at: fixture.stationIDs[1],
            direction: .down,
            in: fixture.timetableID,
            target: .all
        )

        let numbers = fixture.route.timetables[0].downTrains.map(\.number)
        #expect(numbers == ["時刻なし", "5時発", "0時発", "通過", "運行なし"])
    }

    @Test("選んだ列車だけを種別で並べ替えた場合、選んだ列車の位置の中で並び替わり、ほかの列車は動かない")
    func sortSelectedTrainsByTrainType() throws {
        var fixture = RouteFixture.make(
            trainTypeNames: ["快速", "普通"],
            trains: [
                .init(number: "1", trainTypeIndex: 1, times: []),
                .init(number: "2", trainTypeIndex: 0, times: []),
                .init(number: "3", trainTypeIndex: 1, times: []),
                .init(number: "4", trainTypeIndex: 0, times: []),
            ]
        )
        let selectedTrainIDs: Set<Train.ID> = [fixture.trainIDs[0], fixture.trainIDs[3]]

        try fixture.route.sortTrainsByTrainType(
            direction: .down,
            in: fixture.timetableID,
            target: .trains(selectedTrainIDs)
        )

        let numbers = fixture.route.timetables[0].downTrains.map(\.number)
        #expect(numbers == ["4", "2", "3", "1"])
    }

    @Test("同じ種別で列車番号が 10 と 9 の列車を種別で並べ替えた場合、桁数の少ない 9 が前になる")
    func sortTrainsByTrainTypeComparesNumberLengthFirst() throws {
        var fixture = RouteFixture.make(
            trains: [
                .init(number: "10", times: []),
                .init(number: "9", times: []),
            ]
        )

        try fixture.route.sortTrainsByTrainType(
            direction: .down,
            in: fixture.timetableID,
            target: .all
        )

        let numbers = fixture.route.timetables[0].downTrains.map(\.number)
        #expect(numbers == ["9", "10"])
    }
}
