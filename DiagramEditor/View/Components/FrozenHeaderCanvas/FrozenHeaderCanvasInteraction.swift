import CoreGraphics

/// キャンバス上の位置。`point` は `region` の座標系で、`FrozenHeaderCanvasContent.draw` の `visibleRect` と同じ座標系。
struct CanvasLocation: Equatable {
    let region: FrozenHeaderRegion
    let point: CGPoint
}

struct CanvasModifiers: OptionSet, Hashable {
    let rawValue: Int

    static let shift = CanvasModifiers(rawValue: 1 << 0)
    static let command = CanvasModifiers(rawValue: 1 << 1)
    static let option = CanvasModifiers(rawValue: 1 << 2)
    static let control = CanvasModifiers(rawValue: 1 << 3)
}

/// ドラッグの移動量は、表示領域の座標での移動量で表す。
enum CanvasPointerEvent {
    case click(CanvasLocation, modifiers: CanvasModifiers, clickCount: Int)
    case dragBegan(CanvasLocation, modifiers: CanvasModifiers)
    case dragChanged(translation: CGSize)
    case dragEnded(translation: CGSize)
}

struct CanvasKeyPress {
    let key: Key
    let modifiers: CanvasModifiers

    enum Key: Equatable {
        case character(Character)
        case upArrow
        case downArrow
        case leftArrow
        case rightArrow
        case returnKey
        case tab
        case escape
        case delete
    }
}

enum CanvasCursor: Equatable {
    case arrow
    case openHand
    case closedHand
}

/// `id` が変わったら入力欄を作り直す。
struct CanvasEditingField {
    let id: AnyHashable
    let bodyRect: CGRect
    let initialText: String
    let onCommit: (String, CommitMove) -> Void
    let onCancel: () -> Void

    enum CommitMove {
        case nextRow
        case nextColumn
        case previousColumn
        case none
    }
}

/// `id` が変わったときだけスクロールする。
struct CanvasRevealRequest: Equatable {
    let id: Int
    let bodyRect: CGRect
    let placement: Placement

    enum Placement {
        case nearestEdge
        case leadingEdge
    }
}

/// スクロールのたびに書き込むため、SwiftUI の再描画を起こさないよう `@Observable` にしない。
final class CanvasScrollPosition {
    var offset: CGPoint?
}

/// キャンバスが前面で選ばれているときに呼ぶ。
struct CanvasPasteboardActions {
    let canCopy: Bool
    let canCut: Bool
    let canPaste: Bool
    let copy: () -> Void
    let cut: () -> Void
    let paste: () -> Void
}
