import DiagramCore
import SwiftUI

extension SelectionInspectorView {
    struct StationSection: View {
        let handlingSummary: StationHandlingSummary
        let timeFieldGroup: StationTimeFieldGroup?
        let onSelectHandling: (StationHandling) -> Void
        let onEnterTime: (String, TimetableCell) -> Void

        var body: some View {
            Section {
                Picker("StationHandling", selection: handlingBinding) {
                    if handlingSummary.commonHandling == nil {
                        Text("MultipleValues")
                            .tag(StationHandling?.none)
                    }

                    ForEach(StationHandling.displayOrder, id: \.self) { handling in
                        Text(handling.title)
                            .tag(StationHandling?.some(handling))
                    }
                }

                ForEach(
                    timeFieldGroup?.fields ?? []
                ) { field in
                    CommittingTextField(
                        title: title(of: field.cell.kind),
                        text: field.text
                    ) { text in
                        onEnterTime(
                            text,
                            field.cell
                        )
                    }
                }
            } header: {
                header
            }
        }

        private var header: Text {
            let stationNames = handlingSummary.stationNames
            let isSingleStation = stationNames.count == 1
            guard
                isSingleStation,
                let stationName = stationNames.first
            else {
                return Text("SelectedStationCount \(stationNames.count)")
            }

            return Text("SelectedStation \(stationName)")
        }

        private var handlingBinding: Binding<StationHandling?> {
            .init(
                get: { handlingSummary.commonHandling },
                set: { newValue in
                    guard let newValue else { return }

                    onSelectHandling(newValue)
                }
            )
        }

        private func title(of kind: StationTime.TimeKind) -> LocalizedStringKey {
            switch kind {
            case .arrival: "Arrival"
            case .departure: "Departure"
            }
        }
    }
}

#Preview {
    let route = Route.sample
    let trains = Array(route.timetables[0].downTrains.prefix(1))
    let handlingSummary = StationHandlingSummary(
        stations: [route.stations[0]],
        trains: trains
    )
    let timeFieldGroup = StationTimeFieldGroup(
        station: route.stations[0],
        train: trains[0]
    )
    if let handlingSummary {
        Form {
            SelectionInspectorView.StationSection(
                handlingSummary: handlingSummary,
                timeFieldGroup: timeFieldGroup,
                onSelectHandling: { _ in },
                onEnterTime: { _, _ in }
            )
        }
        .formStyle(.grouped)
        .frame(width: 280, height: 240)
    }
}
