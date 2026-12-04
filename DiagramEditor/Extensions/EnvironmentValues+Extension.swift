import SwiftUI

extension EnvironmentValues {
    @Entry var document = DiagramDocument()
    @Entry var isDocumentEditable = false
    @Entry var timetableClipboard = TimetableClipboard()
}
