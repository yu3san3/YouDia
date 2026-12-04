import DiagramCore

struct StationTimeFieldGroup {
    let fields: [Field]

    init(
        station: Station,
        train: Train
    ) {
        let stationTime = train.stationTimes[station.id]
        fields = station.timeFormat.timeKinds(for: train.direction).map { kind in
            .init(
                cell: .init(
                    trainID: train.id,
                    stationID: station.id,
                    kind: kind
                ),
                text: stationTime?.time(of: kind)?.timetableText ?? ""
            )
        }
    }

    struct Field: Identifiable {
        let cell: TimetableCell
        let text: String

        var id: TimetableCell { cell }
    }
}
