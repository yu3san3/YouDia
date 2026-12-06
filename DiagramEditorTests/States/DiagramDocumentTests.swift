import DiagramCore
import Foundation
import Testing

@testable import DiagramEditor

@MainActor
struct DiagramDocumentTests {
    @Test("編集を Undo した場合は編集前の路線に戻り、Redo した場合は編集後の路線に戻る")
    func undoAndRedo() {
        let document = DiagramDocument()
        let undoManager = UndoManager()
        undoManager.groupsByEvent = false
        let originalRoute = document.route

        undoManager.beginUndoGrouping()
        document.editRoute(
            actionName: "EditRouteName",
            undoManager: undoManager
        ) { $0.name = "新線" }
        undoManager.endUndoGrouping()
        let editedRoute = document.route

        undoManager.undo()
        let undoneRoute = document.route
        undoManager.redo()
        let redoneRoute = document.route

        #expect(editedRoute.name == "新線")
        #expect(undoneRoute == originalRoute)
        #expect(redoneRoute == editedRoute)
    }

    @Test("編集が途中で失敗した場合、路線は変わらず Undo にも積まれない")
    func failedEdit() {
        let document = DiagramDocument()
        let undoManager = UndoManager()
        let originalRoute = document.route

        try? document.editRoute(
            actionName: "EditRouteName",
            undoManager: undoManager
        ) { route in
            route.name = "新線"
            throw RouteEditingError.trainNotFound
        }

        #expect(document.route == originalRoute)
        #expect(!undoManager.canUndo)
    }
}
