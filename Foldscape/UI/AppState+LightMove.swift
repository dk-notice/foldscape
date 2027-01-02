import Foundation

/// Moving a light with a drag in the picture (steps 21a, 23b) or on the light ball (step 21b), the
/// way `AppState+CameraMove` moves the camera: the light goes into `movingLighting`, which the
/// renderer reads each frame but SwiftUI doesn't observe, and is written into the scene once, as
/// one undo step, when the drag ends. Directional and local lights move; a headlight travels with the camera.
extension AppState {
    /// Whether the light is lighting the scene from behind, as the picture shows it now. Read
    /// once at the start of a drag (`Light.swing`).
    func isBehindScene(_ choice: LightChoice) -> Bool {
        scene.lighting.light(choice)?.isBehindScene(seenFrom: shownScene.camera) ?? false
    }

    /// Swings the light by a drag in degrees in camera view space, from where it is now (moving or not).
    func moveLight(_ choice: LightChoice, right: Double, up: Double, fromBehind: Bool) {
        pause()
        let camera = shownScene.camera
        var lighting = scene.lighting
        lighting.changeLight(choice) { $0.swing(right: right, up: up, fromBehind: fromBehind, inViewOf: camera) }
        movingLighting = lighting
        onViewportNeedsRedraw?()
    }

    /// Puts the light at `inView` (the camera's terms, `Light.inView`): a drag on the light
    /// ball. Like `moveLight`, it lives in `movingLighting` until `commitMovingLight`.
    func placeLight(_ choice: LightChoice, inView: SIMD3<Double>) {
        pause()
        let camera = shownScene.camera
        var lighting = scene.lighting
        lighting.changeLight(choice) { $0.setInView(inView, of: camera) }
        movingLighting = lighting
        onViewportNeedsRedraw?()
    }

    /// Mirrors the light through the picture's plane: lighting the front becomes shining from
    /// behind, at the same spot on the light ball. One undo step.
    func flipLight(_ choice: LightChoice) {
        pause()
        let scene = scene
        let camera = shownScene.camera
        guard let light = scene.lighting.light(choice), light.hasDirection else { return }
        var inView = light.inView(of: camera)
        guard abs(inView.z) > 1e-9 else { return }  // side-on: the mirror image is the same light
        inView.z = -inView.z
        var lighting = scene.lighting
        lighting.changeLight(choice) { $0.setInView(inView, of: camera) }
        set(\.lighting, to: lighting, actionName: "\(choice.name) \(inView.z < 0 ? "Behind" : "in Front")")
    }

    /// Places a directional or local light on the front (`behind == false`) or rim/behind (`behind == true`)
    /// hemisphere in camera view space. No-op when already on that side (with non-zero depth);
    /// nudges an exact side-on light half a degree onto the requested side so the Front / Rim
    /// toggle always responds cleanly. One undo step.
    func setLightSide(_ choice: LightChoice, behind: Bool) {
        pause()
        let scene = scene
        let camera = shownScene.camera
        guard let light = scene.lighting.light(choice), light.hasDirection else { return }
        var inView = light.inView(of: camera)
        if abs(inView.z) > 1e-9 {
            let currentlyBehind = inView.z < 0
            guard currentlyBehind != behind else { return }
            inView.z = behind ? -abs(inView.z) : abs(inView.z)
        } else {
            let rimHold = LightBall.Drag.rimHold
            let xyLength = hypot(inView.x, inView.y)
            if xyLength > 1e-9 {
                inView.x *= rimHold / xyLength
                inView.y *= rimHold / xyLength
            } else {
                inView.x = 0
                inView.y = 0
            }
            let zMag = max(0, 1 - inView.x * inView.x - inView.y * inView.y).squareRoot()
            inView.z = behind ? -zMag : zMag
        }
        var lighting = scene.lighting
        lighting.changeLight(choice) { $0.setInView(inView, of: camera) }
        set(\.lighting, to: lighting, actionName: "\(choice.name) \(behind ? "Behind" : "in Front")")
    }

    /// Writes the moving light into the scene the inspector edits: one undo step, "Move Sun" or
    /// "Move Light".
    func commitMovingLight() {
        guard let lighting = movingLighting else { return }
        movingLighting = nil  // so `set` compares against the light before the drag
        let movedSun = lighting.sun != scene.lighting.sun
        set(\.lighting, to: lighting, actionName: movedSun ? "Move Sun" : "Move Light")
    }

    /// Places a `.local` light at the current viewport camera's world position and turns
    /// `followsCamera` off so orbiting away leaves the bulb anchored in place. One undo step.
    func placeLightAtCamera(_ choice: LightChoice) {
        pause()
        guard let light = scene.lighting.light(choice), light.kind == .local else { return }
        let camera = shownScene.camera
        let centre = shownScene.placement.position
        change(\.lighting, actionName: "Place Light at Camera") {
            $0.changeLight(choice) {
                // Fixed first, so a light that travelled keeps its bulb and fall-off in world units.
                $0 = $0.held(.fixed, camera: camera, around: centre)
                $0.place(at: camera.position, around: centre)
                // A bulb dropped at the camera shines where the camera looks (step 81-1): left
                // aimed at the shape's middle, its beam would rarely be on what is in view.
                $0.aim(at: camera.target, camera: camera, around: centre)
            }
        }
    }

    /// Aim Here (step 81-1): points a local light's beam at the point the picture's camera
    /// orbits, the bulb left where it is. One undo step.
    func aimLightHere(_ choice: LightChoice) {
        pause()
        guard let light = scene.lighting.light(choice), light.kind == .local else { return }
        let camera = shownScene.camera
        let centre = shownScene.placement.position
        change(\.lighting, actionName: "Aim Light Here") {
            $0.changeLight(choice) { $0.aim(at: camera.target, camera: camera, around: centre) }
        }
    }

    /// Aim at Center (step 81-1): a local light's beam back on the middle of what the bulb
    /// stands around, where a new light's is, the bulb left where it is. One undo step.
    func aimLightAtCentre(_ choice: LightChoice) {
        pause()
        guard let light = scene.lighting.light(choice), light.kind == .local else { return }
        let camera = shownScene.camera
        let centre = shownScene.placement.position
        change(\.lighting, actionName: "Aim Light at Center") {
            $0.changeLight(choice) {
                $0.aimAtMiddle(camera: camera, around: centre)
                // Exactly the middle, whatever the rounding: it is what dims the button.
                $0.aimOffset = .zero
            }
        }
    }

    /// Holds a local light another way (fixed, turning with the camera, travelling with it),
    /// leaving it where it is in the picture, with the bulb and fall-off it has (step 78-1).
    /// As the picture's camera sees it, like `setFollowsCamera`. One undo step.
    func setLightPlacement(_ choice: LightChoice, _ placement: Light.Placement, actionName: String? = nil) {
        pause()
        let camera = shownScene.camera
        let centre = shownScene.placement.position
        let name = switch placement {
        case .fixed: "Fixed in World"
        case .turns: "Turns with Camera"
        case .travels: "Travels with Camera"
        }
        change(\.lighting, actionName: actionName ?? "Light \(name)") {
            $0.changeLight(choice) { $0 = $0.held(placement, camera: camera, around: centre) }
        }
    }

    /// Leave It Here (step 79): a bulb that turns or travels with the camera is made Fixed
    /// where it is now, with the bulb and fall-off it has, as choosing Fixed does, under a
    /// name of its own. With Lights keys, it is an edit at the cursor like any other: once a
    /// key there holds the fixed light (at once with Auto-Key on), the lamp rides with the
    /// camera from the key before it and stops here (`Light.blend`).
    ///
    /// A headlight (step 81-2) becomes the Fixed local light that is the same lamp where it
    /// is now: same bulb, fall-off and beam, shining the way the picture's camera looks
    /// (`Light.asTravellingLocal`). It is remembered as a removed headlight is, so switching
    /// the headlight on again brings one with the settings this one had.
    func leaveLightHere(_ choice: LightChoice) {
        // First: while a clip plays, `scene` is still the one from where Play began, and the
        // light to leave (and the headlight to remember) is the one of the moment it stops at.
        pause()
        guard let light = scene.lighting.light(choice) else { return }
        switch light.kind {
        case .local:
            guard light.placement != .fixed else { return }
            setLightPlacement(choice, .fixed, actionName: "Leave Light Here")
        case .headlight:
            let camera = shownScene.camera
            let centre = shownScene.placement.position
            viewport.lastHeadlight = light
            change(\.lighting, actionName: "Leave Headlight Here") {
                $0.changeLight(choice) { $0 = $0.asTravellingLocal.held(.fixed, camera: camera, around: centre) }
            }
        case .directional:
            return
        }
    }

    /// Turns "Follows camera" on or off, leaving the light where it is in the picture: as the
    /// picture's camera sees it, which Custom Camera makes a different one from the scene's.
    func setFollowsCamera(_ choice: LightChoice, _ follows: Bool) {
        // A light that travels with the camera has its angles in the camera's frame, which
        // `withFollowingCamera` would read as the world's: it is held another way instead.
        if scene.lighting.light(choice)?.placement == .travels {
            return setLightPlacement(choice, follows ? .turns : .fixed)
        }
        pause()
        let cameraYaw = shownScene.camera.yaw
        change(\.lighting, actionName: "\(choice == .sun ? "Sun" : "Light") \(follows ? "Follows Camera" : "Fixed in World")") {
            $0.changeLight(choice) { $0 = $0.withFollowingCamera(follows, cameraYaw: cameraYaw) }
        }
    }
}
