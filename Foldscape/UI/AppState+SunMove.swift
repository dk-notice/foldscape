import Foundation

/// Swinging the sun with a drag in the picture (step 21a), the way `AppState+CameraMove` moves
/// the camera: the light goes into `movingLighting`, which the renderer reads each frame but
/// SwiftUI doesn't observe, and is written into the scene once, as one undo step, when the drag ends.
extension AppState {
    /// Whether the sun is lighting the scene from behind, as the picture shows it now. Read once
    /// at the start of a drag (`Lighting.swingSun`).
    var sunIsBehindScene: Bool { scene.lighting.sunIsBehindScene(seenFrom: scene.camera) }

    /// Swings the sun by a drag in degrees, from where it is now (moving or not).
    func moveSun(right: Double, up: Double, fromBehind: Bool) {
        pause()
        var lighting = scene.lighting
        lighting.swingSun(right: right, up: up, fromBehind: fromBehind)
        movingLighting = lighting
    }

    /// Puts the sun at `inView` (the camera's terms, `Lighting.sunInView`): a drag on the light
    /// ball (step 21b). Like `moveSun`, it lives in `movingLighting` until `commitMovingSun`.
    func placeSun(inView: SIMD3<Double>) {
        pause()
        var lighting = scene.lighting
        lighting.setSunInView(inView, of: scene.camera)
        movingLighting = lighting
    }

    /// Mirrors the sun through the picture's plane: lighting the front becomes shining from
    /// behind, at the same spot on the light ball. One undo step.
    func flipSun() {
        let scene = scene
        var lighting = scene.lighting
        var inView = lighting.sunInView(of: scene.camera)
        guard abs(inView.z) > 1e-9 else { return }  // side-on: the mirror image is the same sun
        inView.z = -inView.z
        lighting.setSunInView(inView, of: scene.camera)
        set(\.lighting, to: lighting, actionName: inView.z < 0 ? "Sun Behind" : "Sun in Front")
    }

    /// Writes the moving sun into the scene the inspector edits: one undo step, "Move Sun".
    func commitMovingSun() {
        guard let lighting = movingLighting else { return }
        movingLighting = nil  // so `set` compares against the light before the drag
        set(\.lighting, to: lighting, actionName: "Move Sun")
    }

    /// Turns "Follows camera" on or off, leaving the sun where it is in the picture.
    func setSunFollowsCamera(_ follows: Bool) {
        let scene = scene
        set(\.lighting, to: scene.lighting.withSunFollowingCamera(follows, cameraYaw: scene.camera.yaw),
            actionName: follows ? "Sun Follows Camera" : "Sun Fixed in World")
    }
}
