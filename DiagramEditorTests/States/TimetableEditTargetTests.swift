import DiagramCore
import Testing

@testable import DiagramEditor

@MainActor
struct TimetableEditTargetTests {
    private let route = Route.sample
    private let selection = EditorSelection()

    private var timetable: Timetable { route.timetables[0] }

    @Test("セルを範囲で選んだ場合、駅扱いの集計の対象が範囲にある駅と列車になる")
    func handlingSummaryOfCellRange() throws {
        selection.focus(
            route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 1,
                kind: .arrival
            ))
        selection.extendCellRange(
            to: route.cellInFirstDownTimetable(
                trainIndex: 1,
                stationIndex: 1,
                kind: .departure
            ),
            in: route.firstDownTimetableCellOrder
        )

        let summary = try #require(makeTimetableEditTarget().makeHandlingSummary())

        #expect(summary.stationNames == ["山王"])
        #expect(summary.coverage(of: .pass) == .someTargets)
        #expect(summary.coverage(of: .stop) == .someTargets)
    }

    @Test("1 駅 × 1 列車を選んだ場合だけ、その駅の時刻の欄ができる")
    func stationTimeFieldGroup() throws {
        selection.focus(
            route.cellInFirstDownTimetable(
                trainIndex: 1,
                stationIndex: 1,
                kind: .arrival
            ))

        let fieldGroup = try #require(makeTimetableEditTarget().makeStationTimeFieldGroup())
        selection.extendCellRange(
            to: route.cellInFirstDownTimetable(
                trainIndex: 0,
                stationIndex: 1,
                kind: .arrival
            ),
            in: route.firstDownTimetableCellOrder
        )

        let fieldGroupOfCellRange = makeTimetableEditTarget().makeStationTimeFieldGroup()

        #expect(fieldGroup.fields.map(\.text) == ["1013", "1013"])
        #expect(fieldGroupOfCellRange == nil)
    }

    private func makeTimetableEditTarget() -> TimetableEditTarget {
        .init(
            route: route,
            timetableID: timetable.id,
            direction: .down,
            selection: selection
        )
    }
}
