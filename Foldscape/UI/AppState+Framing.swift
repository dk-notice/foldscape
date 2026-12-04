import AppKit

/// View → Frame Shape and View → Get Out (step 22b). The renderer measures the picture on screen
/// (`Renderer+CameraProbes`, a frame or two on the GPU); the answer is a camera move like a drag:
/// not undone, ⌘0 resets. A beep says there was nothing to do: no shape in sight, or (Get Out) a
/// camera already outside the shape and orbiting its middle.
extension AppState {
    func frameShape() {
        guard let measureFraming else { return }
        let size = renderProgress.pixelSize
        let aspect = Double(size.x) / Double(max(size.y, 1))
        measureCamera { scene in await measureFraming(scene, aspect) }
    }

    func getOut() {
        guard let measureGetOut else { return }
        measureCamera(measureGetOut)
    }

    /// Measures on the picture on screen (mixed or not) and moves the camera there, unless
    /// something else moved the camera or the fractal meanwhile: then the answer is out of date
    /// and is dropped.
    private func measureCamera(_ measure: @escaping (SceneModel) async -> OrbitCamera?) {
        guard !isMeasuringCamera else { return }
        pause()  // during playback the picture's camera changes every frame, so no answer would stay valid
        isMeasuringCamera = true
        let scene = shownScene
        Task {
            let camera = await measure(scene)
            isMeasuringCamera = false
            guard shownScene.camera == scene.camera, shownScene.fractal == scene.fractal,
                  shownScene.placement == scene.placement else { return }
            guard let camera else {
                NSSound.beep()
                return
            }
            moveCamera { $0 = camera }
            commitMovingCamera()
        }
    }
}
