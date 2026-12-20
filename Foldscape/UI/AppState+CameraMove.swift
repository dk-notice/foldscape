import Foundation
import simd

/// Moving the camera from the viewport (drag, scroll, pinch) without making the whole interface
/// follow every mouse event. The camera goes into `movingCamera`, which the renderer reads each
/// frame through `shownScene` but SwiftUI doesn't observe; it's written into the scene once,
/// when the drag, scroll or pinch gesture ends (`ViewportView`). Until then the Camera tab's numbers
/// show where the move started.
extension AppState {
    /// Moves the camera by `change`, applied to where it is now (moving or not).
    func moveCamera(_ change: (inout OrbitCamera) -> Void) {
        // Like any edit, moving the camera stops playback and acts on the paused picture.
        pause()
        stillWheelCommit?.cancel()  // a wheel click or another move: wait again
        var camera = scene.camera
        let previousTarget = camera.target
        change(&camera)
        movingCamera = camera
        if simd_distance(previousTarget, camera.target) > 1e-9 {
            onPivotMoved?()
        }
        onViewportNeedsRedraw?()
    }

    /// Writes the moving camera into the scene (the live scene, the Camera key at the cursor, or
    /// a new Camera key, as any camera edit does).
    func commitMovingCamera() {
        stillWheelCommit?.cancel()
        guard movingCamera != nil else { return }
        scene = scene  // the getter carries the moving camera; the setter writes it and clears it
    }

    /// Commits once nothing has moved the camera for `delay`. A mouse wheel has no gesture
    /// phases, so its move ends when it stops clicking; writing the scene at every click made
    /// the inspector lay out each time and, between keys, added a key at the first click.
    func commitMovingCamera(afterStillFor delay: Duration) {
        stillWheelCommit?.cancel()
        stillWheelCommit = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.commitMovingCamera()
        }
    }
}
