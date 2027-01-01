@testable import Foldscape

/// Short forms for tests whose timelines key every track, so no live scene shows through.
nonisolated extension Timeline {
    /// The picture at `time` over a default live scene; nil with no keys.
    func scene(at time: Double) -> SceneModel? { isEmpty ? nil : scene(at: time, over: SceneModel()) }

    /// The picture at moment `index` (its keys' settings where tracks have one there).
    func sceneAtKey(_ index: Int) -> SceneModel { scene(at: moments[index].time, over: SceneModel()) }
}
