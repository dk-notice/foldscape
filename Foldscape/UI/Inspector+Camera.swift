import SwiftUI

/// The Camera tab's Camera section: what the camera orbits, how far, from which side, how wide.
/// Camera edits write the camera directly: the camera isn't undoable (see `AppState`), so its
/// rows don't report drags.
extension Inspector {
    var cameraSection: some View {
        let cam = state.activeViewportCamera
        return InspectorSection(title: "Camera", isExpanded: $showsCamera, reset: state.resetCamera,
                         status: InspectorStatus.camera(cam),
                         marks: ["camera"]) {
            SliderRow(label: "Field of view", value: camera(\.fieldOfView),
                      bar: SliderTravel(range: OrbitCamera.fieldOfViewRange),
                      help: "Wide: more of the scene and stronger depth, like a wide-angle lens. Narrow: flatter and closer, like a telephoto.",
                      unit: "°",
                      defaultValue: Self.defaultScene.camera.fieldOfView,
                      onDrag: pauseOnTouch)
                .marked("camera.fieldOfView")
            InspectorDisclosure(
                title: "Coordinates",
                summary: Self.cameraCoordinatesSummary(cam),
                animatedPaths: ["camera.target", "camera.distance", "camera.yaw", "camera.pitch"],
                isExpanded: $showsCameraCoordinates,
                help: "Show or hide exact camera Target, Distance, Yaw, Pitch, and Position controls."
            ) {
                row("Target", help: "The point the camera circles around and looks at. ⌘-double-click the picture to make a spot the target.") {
                    HStack(spacing: 4) {
                        ForEach(0..<3, id: \.self) { axis in
                            NumberField(label: "Target \(Self.axisNames[axis])", value: target(axis))
                                .frame(width: 54)
                                .accessibilityLabel("Target \(Self.axisNames[axis])")
                        }
                    }
                }
                .marked("camera.target")
                SliderRow(label: "Distance",
                          value: camera(\.distance),
                          bar: SliderTravel(range: 0.01...20, scale: .logarithmic),
                          help: "How far the camera is from its target. Scrolling in the picture moves it closer or further.",
                          format: .number.precision(.significantDigits(1...4)),
                          defaultValue: Self.defaultScene.camera.distance,
                          onDrag: pauseOnTouch)
                    .marked("camera.distance")
                SliderRow(label: "Yaw", value: camera(\.yaw),
                          bar: SliderTravel(range: -180...180),
                          help: "Circles the camera left or right around its target. Dragging the picture, with Move set to Camera, turns it too.",
                          unit: "°",
                          defaultValue: Self.defaultScene.camera.yaw,
                          onDrag: pauseOnTouch)
                    .marked("camera.yaw")
                SliderRow(label: "Pitch", value: camera(\.pitch),
                          bar: SliderTravel(range: OrbitCamera.pitchRange),
                          help: "Circles the camera up over its target or down below it.",
                          unit: "°",
                          defaultValue: Self.defaultScene.camera.pitch,
                          onDrag: pauseOnTouch)
                    .marked("camera.pitch")
                row("Position", help: "Where the camera is, worked out from the target, distance, yaw and pitch. To change it, use the rows above.") {
                    Text(vector(cam.position))
                }
            }
        }
    }

    static func cameraCoordinatesSummary(_ camera: OrbitCamera) -> String {
        let distance = camera.distance.formatted(.number.precision(.significantDigits(1...3)))
        let yaw = Int((abs(camera.yaw) < 0.5 ? 0.0 : camera.yaw).rounded())
        let pitch = Int((abs(camera.pitch) < 0.5 ? 0.0 : camera.pitch).rounded())
        return "\(distance) · \(yaw)° / \(pitch)°"
    }

    /// A camera value, made safe by the camera's own `clamped()`: a typed yaw wraps round
    /// (270 → −90, the same direction) as dragging the picture does; the rest stop at their ends.
    /// Playback pauses before the camera is read: a camera written to `scene` while playing is
    /// dropped (`AppState.scene`), so a typed value would only have paused.
    func camera(_ keyPath: WritableKeyPath<OrbitCamera, Double>) -> Binding<Double> {
        Binding(get: { state.activeViewportCamera[keyPath: keyPath] },
                set: {
                    if state.usesCustomCamera {
                        var camera = state.activeViewportCamera
                        camera[keyPath: keyPath] = $0
                        state.storeCustomCamera(camera.clamped())
                    } else {
                        state.pause()
                        var camera = state.scene.camera
                        camera[keyPath: keyPath] = $0
                        state.scene.camera = camera.clamped()
                    }
                })
    }

    func target(_ axis: Int) -> Binding<Double> {
        Binding(get: { state.activeViewportCamera.target[axis] },
                set: {
                    if state.usesCustomCamera {
                        var camera = state.activeViewportCamera
                        camera.target[axis] = $0
                        state.storeCustomCamera(camera.clamped())
                    } else {
                        state.pause()
                        var camera = state.scene.camera
                        camera.target[axis] = $0
                        state.scene.camera = camera.clamped()
                    }
                })
    }

    /// Auto-pauses timeline playback when touching a Camera slider (no undo step for camera moves),
    /// unless Custom Camera preview is active (which orbits freely without pausing playback).
    private func pauseOnTouch(_ began: Bool) {
        if began && !state.usesCustomCamera { state.pause() }
    }
}
