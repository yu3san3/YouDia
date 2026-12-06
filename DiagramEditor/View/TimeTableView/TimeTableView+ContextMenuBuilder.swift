import DiagramCore

extension TimeTableView {
    @MainActor
    struct ContextMenuBuilder {
        let actions: TimetableEditingActions

        func itemsOutsideTrains() -> [CanvasMenuItem] {
            [
                .action(
                    title: String(localized: "InsertTrain"),
                    perform: { actions.insertNewTrain(.end) }
                )
            ]
        }

        func items(
            forTrain trainID: Train.ID,
            handlingSummary: StationHandlingSummary?
        ) -> [CanvasMenuItem] {
            let trainItems = trainItems(forTrain: trainID)
            guard let handlingSummary else { return trainItems }

            return handlingItems(summary: handlingSummary) + [.separator] + trainItems
        }

        private func trainItems(forTrain trainID: Train.ID) -> [CanvasMenuItem] {
            [
                .action(
                    title: String(localized: "InsertTrainBefore"),
                    perform: { actions.insertNewTrain(.before(trainID)) }
                ),
                .action(
                    title: String(localized: "InsertTrainAfter"),
                    perform: { actions.insertNewTrain(.after(trainID)) }
                ),
                .separator,
                .action(
                    title: String(localized: "DuplicateTrains"),
                    perform: actions.duplicateSelectedTrains
                ),
                .action(
                    title: String(localized: "DeleteTrains"),
                    perform: actions.removeSelectedTrains
                ),
            ]
        }

        private func handlingItems(summary: StationHandlingSummary) -> [CanvasMenuItem] {
            StationHandling.displayOrder.map { handling in
                let coverage = summary.coverage(of: handling)
                let checkState: CanvasMenuItem.CheckState =
                    switch coverage {
                    case .everyTarget: .on
                    case .someTargets: .mixed
                    case .noTarget: .off
                    }
                return .action(
                    title: String(localized: handling.title),
                    checkState: checkState,
                    perform: { actions.setHandling(handling) }
                )
            }
        }
    }
}
