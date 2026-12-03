import DiagramCore
import Testing

@testable import DiagramEditor

struct StationHandlingSummaryTests {
    private static let stations: [Station] = (0..<2).map { .init(name: "駅\($0)") }

    @Test("全対象が同じ扱いの場合、その扱いだけが全対象に当てはまる")
    func uniformHandling() throws {
        let trains = [
            makeTrain(handlings: [.stop, .stop]),
            makeTrain(handlings: [.stop, .stop]),
        ]

        let summary = try #require(
            StationHandlingSummary(
                stations: Self.stations,
                trains: trains
            )
        )

        #expect(summary.commonHandling == .stop)
        #expect(summary.coverage(of: .stop) == .everyTarget)
        #expect(summary.coverage(of: .pass) == .noTarget)
    }

    @Test("扱いが混ざっている場合、共通の扱いがなく、範囲にある扱いだけが一部の対象に当てはまる")
    func mixedHandling() throws {
        let trains = [
            makeTrain(handlings: [.stop, .pass]),
            makeTrain(handlings: [.notOperated, .stop]),
        ]

        let summary = try #require(
            StationHandlingSummary(
                stations: Self.stations,
                trains: trains
            )
        )

        #expect(summary.commonHandling == nil)
        #expect(summary.coverage(of: .stop) == .someTargets)
        #expect(summary.coverage(of: .pass) == .someTargets)
        #expect(summary.coverage(of: .notOperated) == .someTargets)
        #expect(summary.coverage(of: .notGoThrough) == .noTarget)
    }

    @Test(
        "駅か列車が空の場合、扱いを変える対象がないので値を作らない",
        arguments: [
            (stationCount: 0, trainCount: 1),
            (stationCount: 2, trainCount: 0),
        ]
    )
    func emptyTarget(
        stationCount: Int,
        trainCount: Int
    ) {
        let trains = (0..<trainCount).map { _ in makeTrain(handlings: [.stop, .stop]) }

        let summary = StationHandlingSummary(
            stations: Array(Self.stations.prefix(stationCount)),
            trains: trains
        )

        #expect(summary == nil)
    }

    private func makeTrain(handlings: [StationHandling]) -> Train {
        var train = Train(
            direction: .down,
            trainTypeID: .init()
        )
        for (station, handling) in zip(Self.stations, handlings) {
            train.setHandling(
                handling,
                at: station.id
            )
        }
        return train
    }
}
