import DiagramCore
import SwiftUI

struct StationTimeCopySheet: View {
    let stations: [Station]
    let onCopy: (StationTimeReference, Int) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var sourceStationID: Station.ID?
    @State private var sourceKind = StationTime.TimeKind.departure
    @State private var minutes = 0

    var body: some View {
        Form {
            Picker("SourceStation", selection: $sourceStationID) {
                ForEach(stations) { station in
                    Text(station.name)
                        .tag(Station.ID?.some(station.id))
                }
            }

            Picker("SourceTimeKind", selection: $sourceKind) {
                Text("Arrival")
                    .tag(StationTime.TimeKind.arrival)

                Text("Departure")
                    .tag(StationTime.TimeKind.departure)
            }
            .pickerStyle(.segmented)

            Stepper(value: $minutes, in: -720...720) {
                LabeledContent("MinutesLater") {
                    Text("Minutes \(minutes)")
                        .monospacedDigit()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 380)
        .onAppear {
            sourceStationID = stations.first?.id
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("CopyTime") {
                    if let sourceStationID {
                        onCopy(
                            .init(stationID: sourceStationID, kind: sourceKind),
                            minutes
                        )
                    }
                    dismiss()
                }
                .disabled(sourceStationID == nil)
            }
        }
    }
}

#Preview {
    StationTimeCopySheet(stations: Route.sample.stations) { _, _ in }
}
