import DiagramCore
import SwiftUI

extension SelectionInspectorView {
    struct StationSection: View {
        let handlingSummary: StationHandlingSummary
        let onSelectHandling: (StationHandling) -> Void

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
    }
}

#Preview {
    let route = Route.sample
    let trains = Array(route.timetables[0].downTrains.prefix(1))
    let handlingSummary = StationHandlingSummary(
        stations: [route.stations[0]],
        trains: trains
    )
    if let handlingSummary {
        Form {
            SelectionInspectorView.StationSection(
                handlingSummary: handlingSummary,
                onSelectHandling: { _ in }
            )
        }
        .formStyle(.grouped)
        .frame(width: 280, height: 240)
    }
}
