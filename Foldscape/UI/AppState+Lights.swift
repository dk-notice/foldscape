import Foundation

/// Picking, adding and removing lights (steps 23a, 23b), and switching the headlight on and off
/// (step 29). Each is one undo step; the new light is picked.
extension AppState {
    /// The light the Light tab shows: the picked one, or the last extra light if that one went
    /// away (undo, another key, a file), or the sun when there are none.
    var shownLight: LightChoice {
        guard case .extra(let index) = viewport.selectedLight else { return .sun }
        let count = scene.lighting.lights.count
        return count == 0 ? .sun : .extra(min(index, count - 1))
    }

    /// The light a drag in the picture moves (Move: Light, or Option-drag): the shown light, or
    /// nil for a headlight, which travels with the camera (dragging shows a HUD notice instead).
    var draggableLight: LightChoice? {
        scene.lighting.light(shownLight)?.hasDirection == true ? shownLight : nil
    }

    var canAddLight: Bool { scene.lighting.lights.count < Lighting.maxExtraLights }

    /// Adds a directional light, which starts as a fill light opposite the sun (`Light.fill`).
    /// The headlight has its switch (below).
    func addLight() {
        pause()  // the lights of the frame shown, not of where Play began
        guard canAddLight else { return }
        change(\.lighting, actionName: "Add Light") { $0.lights.append(Light.fill(for: $0)) }
        viewport.selectedLight = .extra(scene.lighting.lights.count - 1)
    }

    // MARK: The headlight's switch (step 29)

    var hasHeadlight: Bool { scene.lighting.lights.contains { $0.kind == .headlight } }

    /// Off can always be pressed; on needs a free place among the extra lights.
    var canSwitchHeadlight: Bool { hasHeadlight || canAddLight }

    /// On: the headlight last switched off or removed comes back as it was (a new one the
    /// first time). Off: the shown light if that is a headlight, otherwise the last one in the
    /// list (an older file may hold several). One undo step either way.
    func switchHeadlight(on: Bool) {
        pause()
        let lights = scene.lighting.lights
        if on {
            guard !hasHeadlight, canAddLight else { return }
            set(\.lighting.lights, to: lights + [viewport.lastHeadlight ?? .headlight], actionName: "Switch Headlight On")
            viewport.selectedLight = .extra(lights.count)
        } else if case .extra(let index) = shownLight, lights[index].kind == .headlight {
            removeLight(at: index, actionName: "Switch Headlight Off")
        } else if let index = lights.lastIndex(where: { $0.kind == .headlight }) {
            removeLight(at: index, actionName: "Switch Headlight Off")
        }
    }

    func removeLight(at index: Int, actionName: String = "Remove Light") {
        pause()
        var lights = scene.lighting.lights
        guard lights.indices.contains(index) else { return }
        if lights[index].kind == .headlight { viewport.lastHeadlight = lights[index] }
        lights.remove(at: index)
        set(\.lighting.lights, to: lights, actionName: actionName)
        // Only the headlight's switch removes a light that isn't shown: the shown one (the sun,
        // or another extra light, whose place may have moved up) then stays shown.
        guard case .extra(let shown) = viewport.selectedLight else { return }
        if shown == index {
            viewport.selectedLight = index > 0 ? .extra(index - 1) : lights.isEmpty ? .sun : .extra(0)
        } else if shown > index {
            viewport.selectedLight = .extra(shown - 1)
        }
    }
}
