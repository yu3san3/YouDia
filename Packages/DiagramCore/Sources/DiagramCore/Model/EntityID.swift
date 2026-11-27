import Foundation

/// 型ごとに別の ID を作るための入れ物。
public struct EntityID<Owner>: Hashable, Sendable {
    private let uuid: UUID

    public init() {
        uuid = UUID()
    }
}
