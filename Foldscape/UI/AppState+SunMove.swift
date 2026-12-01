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
