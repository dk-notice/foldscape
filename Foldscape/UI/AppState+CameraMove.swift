import Foundation
import simd

/// Moving the camera from the viewport (drag, scroll, pinch) without making the whole interface
/// follow every mouse event. The camera goes into `movingCamera`, which the renderer reads each
/// frame through `shownScene` but SwiftUI doesn't observe; it's written into the scene once,
/// when the drag, scroll or pinch gesture ends (`ViewportView`). Until then the Camera tab's numbers
/// show where the move started.
extension AppState {
    /// Moves the camera by `change`, applied to where it is now (moving or not).
    /// When `usesCustomCamera` is on, orbits/zooms/pans the free preview camera without pausing
    /// playback or modifying the animated Camera track.
    func moveCamera(_ change: (inout OrbitCamera) -> Void) {
        if usesCustomCamera {
            stillWheelCommit?.cancel()
            var camera = movingCamera ?? customCamera ?? shownScene.camera
            let previousTarget = camera.target
            change(&camera)
            movingCamera = camera
            if simd_distance(previousTarget, camera.target) > 1e-9 {
                onPivotMoved?()
            }
            onViewportNeedsRedraw?()
            return
        }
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
    /// a new Camera key, as any camera edit does), or into `customCamera` while Custom Camera is on.
    func commitMovingCamera() {
        stillWheelCommit?.cancel()
        guard let moved = movingCamera else { return }
        if usesCustomCamera {
            movingCamera = nil
            storeCustomCamera(moved)
            return
        }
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

    // MARK: Camera Memory Slots [1–4] (step 56)

    /// Saves the current camera into slot `index` (`0..<4`) as one undo step without touching the
    /// fractal, lights, or materials.
    func saveCameraSlot(_ index: Int) {
        guard (0..<CameraSlots.count).contains(index) else { return }
        let current = shownScene.camera.clamped()
        pause()
        commitMovingCamera()
        var next = document
        next.cameraSlots[index] = current
        guard next.cameraSlots != cameraSlots else { return }
        applyDocument(next, actionName: "Save Camera Slot \(index + 1)")
    }

    /// Recalls saved camera slot `index` (`0..<4`), moving only the camera (never touching the
    /// fractal, lights, materials, or undo history, except adding a Camera key when between keys).
    /// Shows a brief HUD notice when the slot is empty.
    func recallCameraSlot(_ index: Int) {
        guard (0..<CameraSlots.count).contains(index) else { return }
        guard let saved = cameraSlots[index] else {
            showViewportNotice("Camera Slot \(index + 1) is empty — click slot or press ⌃⌘\(index + 1) to save")
            return
        }
        moveCamera { $0 = saved }
        commitMovingCamera()
    }

    /// Click handler for a slot button in the viewport HUD: saves into an empty slot (or when
    /// `overwrite` is true, e.g. Option-click), otherwise recalls the saved viewpoint.
    func clickCameraSlot(_ index: Int, overwrite: Bool = false) {
        guard (0..<CameraSlots.count).contains(index) else { return }
        if overwrite || cameraSlots[index] == nil {
            saveCameraSlot(index)
        } else {
            recallCameraSlot(index)
        }
    }

    /// Clears saved camera slot `index` (`0..<4`) as one undo step.
    func clearCameraSlot(_ index: Int) {
        guard (0..<CameraSlots.count).contains(index), cameraSlots[index] != nil else { return }
        pause()
        var next = document
        next.cameraSlots[index] = nil
        applyDocument(next, actionName: "Clear Camera Slot \(index + 1)")
    }

    /// Clears all four camera slots as one undo step.
    func clearAllCameraSlots() {
        guard !cameraSlots.isEmpty else { return }
        pause()
        var next = document
        next.cameraSlots = CameraSlots()
        applyDocument(next, actionName: "Clear Camera Slots")
    }
}
