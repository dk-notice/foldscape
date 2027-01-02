import Foundation
import simd

/// A click in the picture with one of a light's tools (step 82): the surface under the click
/// is measured on the GPU (`Renderer.probeSpot`), then the picked light is aimed at that spot,
/// placed off it or moved so its highlight lands on it (`Light+Spot`). `ViewportView` sends the
/// mouse here; the control channel sends the same call (`light-click`).
extension AppState {
    /// What a click with a light's tool did.
    enum LightClick: Equatable {
        /// The light was changed for this spot, as one undo step.
        case done(SurfaceSpot)
        /// Sky, the inside of the shape, or no picture of the shape yet.
        case noSurface
        /// The picked light is not one the tool works on.
        case notForThisLight
        /// The picture moved on while the spot was measured (or nothing can measure yet).
        case outOfDate
    }

    /// The tool's click at an image point (0…1 across and down), on the light the Light tab
    /// shows. The measurement takes about a frame; the edit is one undo step.
    @discardableResult
    func clickLight(_ tool: LightClickTool, atImageX x: Double, y: Double) async -> LightClick {
        // The spot is measured on the picture shown and the light is the scene's at the
        // cursor: paused, they are the same moment.
        pause()
        let choice = shownLight
        guard let light = scene.lighting.light(choice), tool.works(on: light) else {
            viewport.showNotice(tool.needs)
            return .notForThisLight
        }
        guard let measureSurfaceSpot else { return .outOfDate }
        let measured = shownScene
        let spot = await measureSurfaceSpot(measured, x, y)
        guard pictureStillShows(measured), shownLight == choice else { return .outOfDate }
        guard let spot else {
            viewport.showNotice("No surface under the pointer")
            return .noSurface
        }
        return lightSpot(spot, with: tool, choice)
    }

    /// The edit a tool's click makes once its spot is known: one undo step.
    @discardableResult
    func lightSpot(_ spot: SurfaceSpot, with tool: LightClickTool, _ choice: LightChoice) -> LightClick {
        pause()
        guard let light = scene.lighting.light(choice), tool.works(on: light) else { return .notForThisLight }
        let camera = shownScene.camera
        let centre = shownScene.placement.position
        change(\.lighting, actionName: tool.actionName) {
            $0.changeLight(choice) { light in
                switch tool {
                case .aim:
                    light.aim(at: spot.point, camera: camera, around: centre)
                case .place:
                    let standOff = light.standOff(for: spot, camera: camera, around: centre)
                    light.place(off: spot, by: standOff, camera: camera, around: centre)
                case .highlight:
                    light.putHighlight(on: spot, camera: camera, around: centre)
                }
            }
        }
        return .done(spot)
    }

    /// The Distance to Aim tile: slides a local light's bulb along the line from its aim until
    /// it is `distance` from it (`Light.setDistanceToAim`), as the picture's camera sees it.
    func setLightDistanceToAim(_ choice: LightChoice, _ distance: Double, actionName: String) {
        guard let light = scene.lighting.light(choice), light.kind == .local else { return }
        let camera = shownScene.camera
        let centre = shownScene.placement.position
        change(\.lighting, actionName: actionName) {
            $0.changeLight(choice) { $0.setDistanceToAim(distance, camera: camera, around: centre) }
        }
    }
}
