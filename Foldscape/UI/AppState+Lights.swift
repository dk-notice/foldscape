import Foundation

/// Adding and removing extra lights (step 23a). Each is one undo step; the new light is selected.
extension AppState {
    /// The extra light the Light tab shows: the selected one, or the last if that one went away
    /// (undo, another key, a file). Nil when there are none.
    var shownLightIndex: Int? {
        let count = scene.lighting.lights.count
        return count == 0 ? nil : min(selectedLight, count - 1)
    }

    var canAddLight: Bool { scene.lighting.lights.count < Lighting.maxExtraLights }

    /// A directional light starts as a fill light opposite the sun (`Light.fill`).
    func addLight(_ kind: Light.Kind) {
        guard canAddLight else { return }
        let lighting = scene.lighting
        let light = kind == .headlight ? Light.headlight : Light.fill(for: lighting)
        set(\.lighting.lights, to: lighting.lights + [light],
            actionName: kind == .headlight ? "Add Headlight" : "Add Light")
        selectedLight = lighting.lights.count
    }

    func removeLight(at index: Int) {
        var lights = scene.lighting.lights
        guard lights.indices.contains(index) else { return }
        lights.remove(at: index)
        set(\.lighting.lights, to: lights, actionName: "Remove Light")
        selectedLight = max(index - 1, 0)
    }
}
