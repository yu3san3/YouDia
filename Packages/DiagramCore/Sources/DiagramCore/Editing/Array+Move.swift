import Foundation

extension Array {
    /// SwiftUI の `move(fromOffsets:toOffset:)` と同じく、`destination` は移動前の配列での位置で表す。
    mutating func move(
        fromOffsets source: IndexSet,
        toOffset destination: Int
    ) {
        let movedElements = source.map { self[$0] }
        let destinationAfterRemoval = destination - source.count { $0 < destination }
        for index in source.reversed() {
            remove(at: index)
        }
        insert(contentsOf: movedElements, at: destinationAfterRemoval)
    }

    /// 配列の端を越える場合は何もしない。
    mutating func move(
        at indices: IndexSet,
        by offset: Int
    ) {
        guard
            let firstIndex = indices.first,
            let lastIndex = indices.last
        else { return }

        let destination = offset < 0 ? firstIndex + offset : lastIndex + 1 + offset
        guard (0...count).contains(destination) else { return }

        move(fromOffsets: indices, toOffset: destination)
    }
}
