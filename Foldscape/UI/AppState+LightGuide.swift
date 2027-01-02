import Foundation

/// The Light Guide (step 83): when the window draws it, and for which light.
extension AppState {
    /// Whether the Light Guide is drawn now: its switch is on (View → Light Guide) and lights
    /// are being worked on, which is while the Light tab is showing, the Move picker is on
    /// Light or one of a light's In picture tools is on. In any other tab it would only be in
    /// the picture's way.
    var showsLightGuide: Bool {
        viewport.lightGuideIsOn
            && ((workspace.showsInspector && workspace.inspectorTab == .light)
                || viewport.moveTarget == .light || viewport.lightClickTool != nil)
    }

    /// The guide of the light the Light tab shows, in `scene` (the scene a frame is drawn
    /// from) shown with `lensDistortion`, in a picture `aspect` wide for its height. Nil while
    /// the guide isn't drawn, and for a light that has no place in the scene (the sun, a
    /// directional light, a headlight).
    func lightGuide(in scene: SceneModel, lensDistortion: Double, aspect: Double) -> LightGuide? {
        guard showsLightGuide, let light = scene.lighting.light(shownLight) else { return nil }
        return LightGuide(light: light, camera: scene.camera, around: scene.placement.position,
                          aspect: aspect, lensDistortion: lensDistortion)
    }

    /// The guide over the window's picture as it is now, for the control channel's `state`.
    var lightGuideNow: LightGuide? {
        let scene = pictureScene
        return lightGuide(in: scene, lensDistortion: viewport.debugView == .shaded ? scene.post.lensDistortion : 0,
                          aspect: viewport.aspect)
    }
}
