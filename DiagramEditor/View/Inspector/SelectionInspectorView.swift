import DiagramCore
import SwiftUI

struct SelectionInspectorView: View {
    let trains: [Train]
    let trainTypes: [TrainType]
    let actions: TimetableEditingActions?
    @Binding var isRemarkFocusRequested: Bool

    var body: some View {
        let trainIDs = Set(trains.map(\.id))

        if trains.isEmpty {
            ContentUnavailableView(
                "NoTrainSelected",
                systemImage: "tram",
                description: Text("NoTrainSelectedDescription")
            )
        } else {
            Form {
                Section {
                    CommittingTextField(
                        title: "TrainNumber",
                        text: commonValue(\.number) ?? "",
                        prompt: commonValue(\.number) == nil ? Text("MultipleValues") : nil
                    ) { newValue in
                        actions?.updateTrains(
                            trainIDs,
                            "EditTrainNumber"
                        ) { $0.number = newValue }
                    }

                    Picker("TrainType", selection: trainTypeBinding(trainIDs)) {
                        if commonValue(\.trainTypeID) == nil {
                            Text("MultipleValues")
                                .tag(TrainType.ID?.none)
                        }

                        ForEach(trainTypes) { trainType in
                            Text(trainType.name)
                                .tag(TrainType.ID?.some(trainType.id))
                        }
                    }

                    CommittingTextField(
                        title: "TrainName",
                        text: commonValue(\.name) ?? "",
                        prompt: commonValue(\.name) == nil ? Text("MultipleValues") : nil
                    ) { newValue in
                        actions?.updateTrains(
                            trainIDs,
                            "EditTrainName"
                        ) { $0.name = newValue }
                    }

                    CommittingTextField(
                        title: "SuffixNumber",
                        text: commonValue(\.suffixNumber) ?? "",
                        prompt: commonValue(\.suffixNumber) == nil ? Text("MultipleValues") : nil
                    ) { newValue in
                        actions?.updateTrains(
                            trainIDs,
                            "EditSuffixNumber"
                        ) {
                            $0.suffixNumber = newValue
                        }
                    }
                } header: {
                    Text("SelectedTrainCount \(trains.count)")
                }

                Section("Remark") {
                    CommittingTextField(
                        title: "Remark",
                        text: commonValue(\.remark) ?? "",
                        prompt: commonValue(\.remark) == nil ? Text("MultipleValues") : nil,
                        axis: .vertical,
                        isFocusRequested: $isRemarkFocusRequested
                    ) { newValue in
                        actions?.updateTrains(
                            trainIDs,
                            "EditRemark"
                        ) { $0.remark = newValue }
                    }
                    .labelsHidden()
                }

                if let handlingSummary = actions?.handlingSummary {
                    StationSection(
                        handlingSummary: handlingSummary,
                        timeFieldGroup: actions?.stationTimeFieldGroup,
                        onSelectHandling: { handling in
                            actions?.setHandling(handling)
                        },
                        onEnterTime: { text, cell in
                            try? actions?.enterTime(
                                text,
                                at: cell
                            )
                        }
                    )
                }
            }
            .formStyle(.grouped)
            .disabled(actions == nil)
            .id(trainIDs)
        }
    }

    private func trainTypeBinding(_ trainIDs: Set<Train.ID>) -> Binding<TrainType.ID?> {
        .init(
            get: { commonValue(\.trainTypeID) },
            set: { newValue in
                guard let newValue else { return }

                actions?.updateTrains(
                    trainIDs,
                    "ChangeTrainType"
                ) { $0.trainTypeID = newValue }
            }
        )
    }

    private func commonValue<Value: Equatable>(_ keyPath: KeyPath<Train, Value>) -> Value? {
        let values = trains.map { $0[keyPath: keyPath] }
        let firstValue = values.first
        let isAllSame = values.allSatisfy { $0 == firstValue }
        guard
            let firstValue,
            isAllSame
        else { return nil }

        return firstValue
    }
}

#Preview {
    SelectionInspectorView(
        trains: Array(Route.sample.timetables[0].downTrains.prefix(1)),
        trainTypes: Route.sample.trainTypes,
        actions: nil,
        isRemarkFocusRequested: .constant(false)
    )
    .frame(width: 280, height: 400)
}
