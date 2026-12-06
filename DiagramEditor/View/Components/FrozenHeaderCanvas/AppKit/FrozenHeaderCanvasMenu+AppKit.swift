#if os(macOS)
    import AppKit

    extension FrozenHeaderCanvasView {
        final class ClosureMenuItem: NSMenuItem {
            private let perform: () -> Void

            init(
                title: String,
                perform: @escaping () -> Void
            ) {
                self.perform = perform

                super.init(
                    title: title,
                    action: #selector(performAction),
                    keyEquivalent: ""
                )
                target = self
            }

            @available(*, unavailable)
            required init(coder: NSCoder) {
                fatalError("init(coder:) has not been implemented")
            }

            static func menu(of items: [CanvasMenuItem]) -> NSMenu {
                let menu = NSMenu()
                for item in items {
                    switch item {
                    case let .action(title, checkState, perform):
                        let menuItem = ClosureMenuItem(
                            title: title,
                            perform: perform
                        )
                        menuItem.state =
                            switch checkState {
                            case .off: .off
                            case .on: .on
                            case .mixed: .mixed
                            }
                        menu.addItem(menuItem)

                    case .separator:
                        menu.addItem(.separator())
                    }
                }
                return menu
            }

            @objc private func performAction() {
                perform()
            }
        }
    }
#endif
