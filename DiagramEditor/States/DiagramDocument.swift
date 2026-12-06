//
//  DiagramDocument.swift
//  DiagramEditor
//
//  Created by 丹羽雄一朗 on 2022/12/03.
//

import DiagramCore
import OuDiaRouteConversion
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static var oudiaDocument: UTType {
        UTType(importedAs: "com.takeokm.oudia.text")
    }
}

@Observable
final class DiagramDocument {
    private(set) var route: Route

    /// 読み込んだときの元のファイル。保存しても読み込み直さない。`.oud` には ID が無く、読み込み直すと今の `route` の ID と合わなくなるため。
    private let file: OuDiaFile

    init() {
        (route, file) = OuDiaFile.makeNew()
    }

    private init(
        route: Route,
        file: OuDiaFile
    ) {
        self.route = route
        self.file = file
    }

    /// 変更が無い場合は、Undo に積まない。
    func editRoute(
        actionName: LocalizedStringResource,
        undoManager: UndoManager?,
        _ body: (inout Route) throws -> Void
    ) rethrows {
        var editedRoute = route
        try body(&editedRoute)
        guard editedRoute != route else { return }

        replaceRoute(
            with: editedRoute,
            actionName: actionName,
            undoManager: undoManager
        )
    }

    private func replaceRoute(
        with newRoute: Route,
        actionName: LocalizedStringResource,
        undoManager: UndoManager?
    ) {
        let previousRoute = route
        undoManager?.registerUndo(withTarget: self) { document in
            document.replaceRoute(
                with: previousRoute,
                actionName: actionName,
                undoManager: undoManager
            )
        }
        undoManager?.setActionName(String(localized: actionName))
        route = newRoute
    }
}

extension DiagramDocument: ReferenceFileDocument {
    static var readableContentTypes: [UTType] { [.oudiaDocument] }

    convenience init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let (route, file) = try OuDiaFile.read(data)
        self.init(
            route: route,
            file: file
        )
    }

    func snapshot(contentType: UTType) throws -> Route {
        route
    }

    func fileWrapper(
        snapshot: Route,
        configuration: WriteConfiguration
    ) throws -> FileWrapper {
        let data = try file.data(writing: snapshot)
        return .init(regularFileWithContents: data)
    }
}
