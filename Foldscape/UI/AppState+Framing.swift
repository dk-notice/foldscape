import AppKit

/// View → Frame Shape and View → Get Out (step 22b). The renderer measures the picture on screen
/// (`Renderer+CameraProbes`, a frame or two on the GPU); the answer is a camera move like a drag:
/// not undone, ⌘0 resets. A beep and a brief HUD notice say there was nothing to do: no shape in
/// sight, or (Get Out) a camera already outside the shape and orbiting its middle.
extension AppState {
    func frameShape() {
        guard let measureFraming else { return }
        let size = renderProgress.pixelSize
        let aspect = Double(size.x) / Double(max(size.y, 1))
        measureCamera(nothingToDo: "No shape in view to frame") { scene in await measureFraming(scene, aspect) }
    }

    func getOut() {
        guard let measureGetOut else { return }
        measureCamera(nothingToDo: "Already outside the shape", measureGetOut)
    }

    /// Awaits Frame Shape for the control channel (no alert beep; returns the moved camera or an error).
    func frameShapeFromControl() async -> Result<OrbitCamera, ControlError> {
        guard let measureFraming else { return .failure(ControlError("renderer framing probe is not ready")) }
        let size = renderProgress.pixelSize
        let aspect = Double(size.x) / Double(max(size.y, 1))
        return await measureCameraAsync(nothingToDo: "no shape in view to frame") { scene in
            await measureFraming(scene, aspect)
        }
    }

    /// Awaits Get Out for the control channel (no alert beep; returns the moved camera or an error).
    func getOutFromControl() async -> Result<OrbitCamera, ControlError> {
        guard let measureGetOut else { return .failure(ControlError("renderer get-out probe is not ready")) }
        return await measureCameraAsync(nothingToDo: "camera is already outside the shape") { scene in
            await measureGetOut(scene)
        }
    }

    /// Measures on the picture on screen (mixed or not) and moves the camera there, unless
    /// something else moved the camera or the fractal meanwhile: then the answer is out of date
    /// and is dropped.
    private func measureCamera(nothingToDo: String,
                               _ measure: @escaping (SceneModel) async -> OrbitCamera?) {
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
                onBeep()
                showViewportNotice(nothingToDo)
                return
            }
            moveCamera { $0 = camera }
            commitMovingCamera()
        }
    }

    private func measureCameraAsync(nothingToDo: String,
                                    _ measure: (SceneModel) async -> OrbitCamera?) async -> Result<OrbitCamera, ControlError> {
        guard !isMeasuringCamera else { return .failure(ControlError("camera measurement already in progress")) }
        pause()
        isMeasuringCamera = true
        let scene = shownScene
        let camera = await measure(scene)
        isMeasuringCamera = false
        guard shownScene.camera == scene.camera, shownScene.fractal == scene.fractal,
              shownScene.placement == scene.placement else {
            return .failure(ControlError("scene changed while measuring camera"))
        }
        guard let camera else { return .failure(ControlError(nothingToDo)) }
        moveCamera { $0 = camera }
        commitMovingCamera()
        return .success(camera)
    }
}
