import DiagramCore
import SwiftUI

struct SelectionInspectorView: View {
    let trains: [Train]
    let trainTypes: [TrainType]
    let handlingSummary: StationHandlingSummary?
    let stationTimeFieldGroup: StationTimeFieldGroup?
    let actions: TimetableEditingActions?
    @Binding var focusRequestedField: FocusableInspectorField?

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
                        prompt: commonValue(\.number) == nil ? Text("MultipleValues") : nil,
                        isFocusRequested: focusRequestBinding(for: .number)
                    ) { newValue in
                        actions?.editTrains(
                            trainIDs,
                            actionName: "EditTrainNumber"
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
                        prompt: commonValue(\.name) == nil ? Text("MultipleValues") : nil,
                        isFocusRequested: focusRequestBinding(for: .name)
                    ) { newValue in
                        actions?.editTrains(
                            trainIDs,
                            actionName: "EditTrainName"
                        ) { $0.name = newValue }
                    }

                    CommittingTextField(
                        title: "SuffixNumber",
                        text: commonValue(\.suffixNumber) ?? "",
                        prompt: commonValue(\.suffixNumber) == nil ? Text("MultipleValues") : nil
                    ) { newValue in
                        actions?.editTrains(
                            trainIDs,
                            actionName: "EditSuffixNumber"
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
                        isFocusRequested: focusRequestBinding(for: .remark)
                    ) { newValue in
                        actions?.editTrains(
                            trainIDs,
                            actionName: "EditRemark"
                        ) { $0.remark = newValue }
                    }
                    .labelsHidden()
                }

                if let handlingSummary {
                    StationSection(
                        handlingSummary: handlingSummary,
                        timeFieldGroup: stationTimeFieldGroup,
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

    private func focusRequestBinding(for field: FocusableInspectorField) -> Binding<Bool> {
        .init(
            get: { focusRequestedField == field },
            set: { isRequested in
                focusRequestedField = isRequested ? field : nil
            }
        )
    }

    private func trainTypeBinding(_ trainIDs: Set<Train.ID>) -> Binding<TrainType.ID?> {
        .init(
            get: { commonValue(\.trainTypeID) },
            set: { newValue in
                guard let newValue else { return }

                actions?.editTrains(
                    trainIDs,
                    actionName: "ChangeTrainType"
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

enum FocusableInspectorField {
    case number
    case name
    case remark
}

#Preview {
    SelectionInspectorView(
        trains: Array(Route.sample.timetables[0].downTrains.prefix(1)),
        trainTypes: Route.sample.trainTypes,
        handlingSummary: nil,
        stationTimeFieldGroup: nil,
        actions: nil,
        focusRequestedField: .constant(nil)
    )
    .frame(width: 280, height: 400)
}
