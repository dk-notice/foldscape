import SwiftUI

/// The Camera tab's Camera section: what the camera orbits, how far, from which side, how wide.
/// Three rows of number tiles and the position they give (step 72-1; the orbit numbers were a
/// collapsed Coordinates group of full-width bars before). Camera edits write the camera
/// directly: the camera isn't undoable (see `AppState`), so its tiles don't report drags.
extension Inspector {
    var cameraSection: some View {
        let cam = state.activeViewportCamera
        return InspectorSection(title: "Camera", isExpanded: $showsCamera, reset: state.resetCamera,
                         status: InspectorStatus.camera(cam),
                         marks: ["camera"]) {
            ScrubFieldRow(marks: ["camera.fieldOfView", "camera.distance"]) {
                cameraTile("Field of view", \.fieldOfView,
                           bar: SliderTravel(range: OrbitCamera.fieldOfViewRange), unit: "°",
                           help: "Wide: more of the scene and stronger depth, like a wide-angle lens. Narrow: flatter and closer, like a telephoto.")
                    .marked("camera.fieldOfView")
                // No bar: how far is far depends on the scene, from a crevice at 0.001 to a
                // landscape at hundreds. A bar over part of that (0.01 to 20, until step 72-1)
                // made the camera jump to its end when scrubbed from outside it. It scrubs by a
                // share of its value a point, as fog's Distance does.
                cameraTile("Distance", \.distance,
                           bar: SliderTravel(range: OrbitCamera.distanceRange, scale: .logarithmic),
                           showsBar: false, scrubPerPoint: Self.distancePerPoint, nudgeAmount: Self.distanceNudge,
                           format: .number.precision(.significantDigits(1...4)),
                           help: "How far the camera is from its target. Scrolling in the picture moves it closer or further.")
                    .marked("camera.distance")
            }
            ScrubFieldRow(marks: ["camera.yaw", "camera.pitch"]) {
                cameraTile("Yaw", \.yaw, bar: SliderTravel(range: -180...180), unit: "°",
                           help: "Circles the camera left or right around its target. Dragging the picture, with Move set to Camera, turns it too.")
                    .marked("camera.yaw")
                cameraTile("Pitch", \.pitch, bar: SliderTravel(range: OrbitCamera.pitchRange), unit: "°",
                           help: "Circles the camera up over its target or down below it.")
                    .marked("camera.pitch")
            }
            // The target has no natural range, so its tiles have no bar. A point of scrub moves
            // it by a share of the camera's distance, not a fixed amount: the same drag serves
            // a close-up at 0.01 and a whole shape at 5, as a pan in the picture does.
            ScrubFieldRow(marks: ["camera.target"]) {
                ForEach(0..<3, id: \.self) { axis in
                    cameraTile("Target \(Self.axisNames[axis].uppercased())", \.target[axis],
                               bar: SliderTravel(range: OrbitCamera.targetRange), showsBar: false,
                               scrubPerPoint: cam.distance * Self.targetPerPoint,
                               nudgeAmount: cam.distance * Self.targetNudge,
                               format: .number.precision(.significantDigits(1...4)),
                               help: "The point the camera circles around and looks at. ⌘-double-click the picture to make a spot the target.")
                        .marked(axis: axis, of: "camera.target")
                }
            }
            tileReadout("Position", vector(cam.position),
                        help: "Where the camera is, worked out from the target, distance, yaw and pitch. To change it, use the tiles above.")
        }
    }

    /// Distance's speeds, as shares of its value, the ones fog's Distance has (step 71-3): one
    /// percent a point halves or doubles it in seventy points, an arrow key moves it five percent.
    static let distancePerPoint = 0.01, distanceNudge = 0.05

    /// The target's speeds, as shares of the camera's distance: half a percent a point crosses
    /// the distance in two hundred points, and an arrow key moves it five times that. First
    /// guesses, to be tuned by hand.
    static let targetPerPoint = 0.005, targetNudge = 0.025

    /// One camera number as a tile. Option-click puts back the default scene's value, with no
    /// undo step, like every camera edit here.
    private func cameraTile(_ label: String, _ keyPath: WritableKeyPath<OrbitCamera, Double>,
                            bar: SliderTravel, unit: String = "", showsBar: Bool = true,
                            scrubPerPoint: Double? = nil, nudgeAmount: Double? = nil,
                            format: FloatingPointFormatStyle<Double>? = nil, help: String) -> ScrubField {
        ScrubField(label: label, value: camera(keyPath), travel: bar, help: help,
                   format: format ?? NumberField.format(unit: unit),
                   defaultValue: Self.defaultScene.camera[keyPath: keyPath],
                   onDrag: pauseOnTouch,
                   scrubPerPoint: scrubPerPoint, nudgeAmount: nudgeAmount, unit: unit, showsBar: showsBar)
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

    func target(_ axis: Int) -> Binding<Double> { camera(\.target[axis]) }

    /// Auto-pauses timeline playback when touching a Camera tile (no undo step for camera moves),
    /// unless Custom Camera preview is active (which orbits freely without pausing playback).
    private func pauseOnTouch(_ began: Bool) {
        if began && !state.usesCustomCamera { state.pause() }
    }
}
