import CoreGraphics
import SwiftUI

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

/// ドラッグの `translation` は表示領域の座標での移動量で、`bodyPoint` は今の位置を、本体が見えている範囲に収めて本体の座標で表す。
enum CanvasPointerEvent {
    case click(CanvasLocation, modifiers: CanvasModifiers, clickCount: Int)
    /// 右クリックか Control+クリック
    case secondaryClick(CanvasLocation)
    case dragBegan(CanvasLocation, modifiers: CanvasModifiers)
    case dragChanged(translation: CGSize, bodyPoint: CGPoint)
    case dragEnded(translation: CGSize, bodyPoint: CGPoint)
    /// ドラッグ中に Escape キーを押した
    case dragCancelled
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

/// ドラッグ中にポインタが本体の端から `edgeWidth` 以内に近づいたら、`axes` が含む軸の向きにスクロールする。`edgeWidth` が 0 なら、本体の外に出てからスクロールする。
struct CanvasAutoscroll: Equatable {
    let axes: Axis.Set
    let edgeWidth: CGFloat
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

enum CanvasMenuItem {
    case action(
        title: String,
        checkState: CheckState = .off,
        perform: () -> Void
    )
    case separator

    enum CheckState {
        case off
        case on
        case mixed
    }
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
