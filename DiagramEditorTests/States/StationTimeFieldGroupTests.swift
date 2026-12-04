import DiagramCore
import Testing

@testable import DiagramEditor

struct StationTimeFieldGroupTests {
    @Test("上りの列車の場合、欄の種類が上りの時刻表の行と同じになる")
    func upTrainFieldKinds() {
        let station = Station(
            name: "駅",
            timeFormat: .arrivalForDown
        )
        let train = Train(
            direction: .up,
            trainTypeID: .init()
        )

        let fieldGroup = StationTimeFieldGroup(
            station: station,
            train: train
        )

        #expect(fieldGroup.fields.map(\.cell.kind) == [.departure])
    }

    @Test("着時刻がなく発時刻がある場合、着の欄が空になり、発の欄が時刻表と同じ書き方になる")
    func fieldTexts() throws {
        let station = Station(
            name: "駅",
            timeFormat: .arrivalAndDeparture
        )
        var train = Train(
            direction: .down,
            trainTypeID: .init()
        )
        let departureTime = try #require(
            TrainTime(
                hour: 9,
                minute: 5
            )
        )
        train.setTime(
            departureTime,
            of: .departure,
            at: station.id
        )

        let fieldGroup = StationTimeFieldGroup(
            station: station,
            train: train
        )

        #expect(fieldGroup.fields.map(\.text) == ["", "905"])
    }
}
