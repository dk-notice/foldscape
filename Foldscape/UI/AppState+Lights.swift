import Foundation

/// Picking, adding and removing lights (steps 23a, 23b). Adding or removing is one undo step;
/// the new light is picked.
extension AppState {
    /// The light the Light tab shows: the picked one, or the last extra light if that one went
    /// away (undo, another key, a file), or the sun when there are none.
    var shownLight: LightChoice {
        guard case .extra(let index) = selectedLight else { return .sun }
        let count = scene.lighting.lights.count
        return count == 0 ? .sun : .extra(min(index, count - 1))
    }

    /// The light a drag in the picture moves (Move: Light, or Option-drag): the shown light, or
    /// nil for a headlight, which sits at the camera: dragging moves the camera instead.
    var draggableLight: LightChoice? {
        scene.lighting.light(shownLight)?.kind == .directional ? shownLight : nil
    }

    var canAddLight: Bool { scene.lighting.lights.count < Lighting.maxExtraLights }

    /// A directional light starts as a fill light opposite the sun (`Light.fill`).
    func addLight(_ kind: Light.Kind) {
        guard canAddLight else { return }
        let lighting = scene.lighting
        let light = kind == .headlight ? Light.headlight : Light.fill(for: lighting)
        set(\.lighting.lights, to: lighting.lights + [light],
            actionName: kind == .headlight ? "Add Headlight" : "Add Light")
        selectedLight = .extra(lighting.lights.count)
    }

    func removeLight(at index: Int) {
        var lights = scene.lighting.lights
        guard lights.indices.contains(index) else { return }
        lights.remove(at: index)
        set(\.lighting.lights, to: lights, actionName: "Remove Light")
        selectedLight = index > 0 ? .extra(index - 1) : lights.isEmpty ? .sun : .extra(0)
    }
}
