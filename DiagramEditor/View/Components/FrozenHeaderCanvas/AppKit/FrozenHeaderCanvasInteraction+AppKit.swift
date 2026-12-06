#if os(macOS)
    import AppKit

    extension CanvasModifiers {
        init(_ flags: NSEvent.ModifierFlags) {
            var modifiers: CanvasModifiers = []
            if flags.contains(.shift) { modifiers.insert(.shift) }
            if flags.contains(.command) { modifiers.insert(.command) }
            if flags.contains(.option) { modifiers.insert(.option) }
            if flags.contains(.control) { modifiers.insert(.control) }
            self = modifiers
        }
    }

    extension CanvasKeyPress {
        private static let escapeKeyCode: UInt16 = 53

        init?(_ event: NSEvent) {
            let key: Key
            switch event.specialKey {
            case .upArrow: key = .upArrow
            case .downArrow: key = .downArrow
            case .leftArrow: key = .leftArrow
            case .rightArrow: key = .rightArrow
            case .carriageReturn, .enter: key = .returnKey
            case .tab: key = .tab
            case .backTab: key = .tab
            case .delete, .deleteForward: key = .delete

            case nil:
                if event.keyCode == Self.escapeKeyCode {
                    key = .escape
                } else if let character = event.charactersIgnoringModifiers?.first {
                    key = .character(character)
                } else {
                    return nil
                }

            default:
                return nil
            }
            self.init(
                key: key,
                modifiers: .init(event.modifierFlags)
            )
        }
    }
#endif
