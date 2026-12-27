import Foundation

/// View → Frame Shape and View → Get Out (step 22b). The renderer measures the picture on screen
/// (`Renderer+CameraProbes`, a frame or two on the GPU); the answer is a camera move like a drag:
/// not undone, ⌘0 resets. A beep and a brief HUD notice say there was nothing to do: no shape in
/// sight, or (Get Out) a camera already outside the shape and orbiting its middle.
extension AppState {
    func frameShape() {
        guard let measureFraming else { return }
        let aspect = viewport.aspect
        measureCamera(nothingToDo: "No shape in view to frame") { scene in await measureFraming(scene, aspect) }
    }

    func getOut() {
        guard let measureGetOut else { return }
        measureCamera(nothingToDo: "Already outside the shape", measureGetOut)
    }

    /// Awaits Frame Shape for the control channel (no alert beep; returns the moved camera or an error).
    func frameShapeFromControl() async throws -> OrbitCamera {
        guard let measureFraming else { throw ControlError("renderer framing probe is not ready") }
        let aspect = viewport.aspect
        return try await measureCameraAsync(nothingToDo: "no shape in view to frame") { scene in
            await measureFraming(scene, aspect)
        }
    }

    /// Awaits Get Out for the control channel (no alert beep; returns the moved camera or an error).
    func getOutFromControl() async throws -> OrbitCamera {
        guard let measureGetOut else { throw ControlError("renderer get-out probe is not ready") }
        return try await measureCameraAsync(nothingToDo: "camera is already outside the shape") { scene in
            await measureGetOut(scene)
        }
    }

    /// Whether the picture still has the camera, fractal and placement it had as `measured`: if
    /// not, an answer measured on it (a framing, a probe of the surface) is out of date.
    func pictureStillShows(_ measured: SceneModel) -> Bool {
        shownScene.camera == measured.camera && shownScene.fractal == measured.fractal
            && shownScene.placement == measured.placement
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
            guard pictureStillShows(scene) else { return }
            guard let camera else {
                onBeep()
                viewport.showNotice(nothingToDo)
                return
            }
            moveCamera { $0 = camera }
            commitMovingCamera()
        }
    }

    private func measureCameraAsync(nothingToDo: String,
                                    _ measure: (SceneModel) async -> OrbitCamera?) async throws -> OrbitCamera {
        guard !isMeasuringCamera else { throw ControlError("camera measurement already in progress") }
        pause()
        isMeasuringCamera = true
        let scene = shownScene
        let camera = await measure(scene)
        isMeasuringCamera = false
        guard pictureStillShows(scene) else {
            throw ControlError("scene changed while measuring camera")
        }
        guard let camera else { throw ControlError(nothingToDo) }
        moveCamera { $0 = camera }
        commitMovingCamera()
        return camera
    }
}
