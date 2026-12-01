import Foundation

/// Moving the camera from the viewport (drag, scroll, pinch) without making the whole interface
/// follow every mouse event. The camera goes into `movingCamera`, which the renderer reads each
/// frame through `shownScene` but SwiftUI doesn't observe; it's written into the scene once,
/// when the drag ends or shortly after the last scroll. Until then the Camera tab's numbers
/// show where the move started.
extension AppState {
    /// Moves the camera by `change`, applied to where it is now (moving or not).
    func moveCamera(_ change: (inout OrbitCamera) -> Void) {
        // Like any edit, moving the camera stops playback and acts on the paused picture.
        if isPlaying { pause() }
        var camera = scene.camera
        change(&camera)
        movingCamera = camera
    }

    /// Writes the moving camera into the scene (the live scene, the key at the cursor, or a
    /// new key between keys, as any camera edit does).
    func commitMovingCamera() {
        cameraCommitTask?.cancel()
        cameraCommitTask = nil
        guard movingCamera != nil else { return }
        scene = scene  // the getter carries the moving camera; the setter writes it and clears it
    }

    /// Commits once the camera has been still for a moment: scrolling and pinching have no
    /// "mouse up" to say they've ended.
    func commitMovingCameraSoon() {
        cameraCommitTask?.cancel()
        cameraCommitTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.2))
            guard !Task.isCancelled else { return }
            self?.commitMovingCamera()
        }
    }
}
