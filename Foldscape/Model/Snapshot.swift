import Foundation

/// An ephemeral visual bookmark captured during exploration (`⌘B`). Lives only in the current
/// session (`StudioState.snapshots`, not saved in `.foldscape` files); can be reloaded anytime,
/// paired into Mixer A/B, appended to the Timeline, or promoted to a saved user preset.
nonisolated struct Snapshot: Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    var scene: SceneModel

    init(id: UUID = UUID(), name: String, scene: SceneModel) {
        self.id = id
        self.name = name
        self.scene = scene
    }
}
