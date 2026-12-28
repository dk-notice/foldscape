import Foundation
import simd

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

    /// What a new bulb starts as, here and now (`Light.bulb`): also what its tiles go back to.
    var newBulb: Light {
        let camera = activeViewportCamera
        return .bulb(for: scene.lighting, reach: simd_length(camera.position - scene.placement.position))
    }

    /// Adds a local bulb where a fill light would shine from, opposite the sun (`Light.bulb`).
    /// The headlight has its own place in the picker (below).
    func addLight() {
        pause()  // the lights of the frame shown, not of where Play began
        guard canAddLight else { return }
        let bulb = newBulb
        change(\.lighting, actionName: "Add Light") { $0.lights.append(bulb) }
        viewport.selectedLight = .extra(scene.lighting.lights.count - 1)
    }

    /// A light's switch (step 71b-1): off, it lights nothing and keeps its settings. One undo
    /// step, named for the light: "Switch Sun Off", "Switch Headlight On", "Switch Light 2 Off".
    func switchLight(_ choice: LightChoice, on: Bool) {
        pause()
        guard let light = scene.lighting.light(choice), light.isOn != on else { return }
        let name = light.kind == .headlight ? "Headlight" : choice.name
        change(\.lighting, actionName: "Switch \(name) \(on ? "On" : "Off")") {
            $0.changeLight(choice) { $0.isOn = on }
        }
    }

    // MARK: The headlight (steps 29, 71b-1)

    /// The scene's headlight, on or off: the shown light if that is one, otherwise the last
    /// in the list (an older file may hold several).
    var headlight: LightChoice? {
        let lights = scene.lighting.lights
        if case .extra(let index) = shownLight, lights[index].kind == .headlight { return shownLight }
        return lights.lastIndex { $0.kind == .headlight }.map { .extra($0) }
    }

    var hasHeadlight: Bool { headlight != nil }

    /// Whether a headlight is shining.
    var headlightIsOn: Bool { scene.lighting.lights.contains { $0.kind == .headlight && $0.isOn } }

    /// A headlight in the scene can always be switched; a first one needs a free place among
    /// the extra lights.
    var canSwitchHeadlight: Bool { hasHeadlight || canAddLight }

    /// On: the scene's headlight is switched on and shown; with none, one is added, the one
    /// last removed as it was (a new one the first time). Off: it stays in the scene with its
    /// settings, as any light switched off does, so they are saved with it (until step 71b-1
    /// off removed it). One undo step either way.
    func switchHeadlight(on: Bool) {
        if let headlight {
            switchLight(headlight, on: on)
            if on { viewport.selectedLight = headlight }
        } else if on, canAddLight {
            pause()
            var light = viewport.lastHeadlight ?? .headlight
            light.isOn = true
            let lights = scene.lighting.lights
            set(\.lighting.lights, to: lights + [light], actionName: "Switch Headlight On")
            viewport.selectedLight = .extra(lights.count)
        }
    }

    func removeLight(at index: Int, actionName: String = "Remove Light") {
        pause()
        var lights = scene.lighting.lights
        guard lights.indices.contains(index) else { return }
        if lights[index].kind == .headlight { viewport.lastHeadlight = lights[index] }
        lights.remove(at: index)
        set(\.lighting.lights, to: lights, actionName: actionName)
        // A light that isn't shown may be removed (the control channel can): the shown one
        // (the sun, or another extra light, whose place may have moved up) then stays shown.
        guard case .extra(let shown) = viewport.selectedLight else { return }
        if shown == index {
            viewport.selectedLight = index > 0 ? .extra(index - 1) : lights.isEmpty ? .sun : .extra(0)
        } else if shown > index {
            viewport.selectedLight = .extra(shown - 1)
        }
    }
}
