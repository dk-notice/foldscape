import simd
@testable import Foldscape

/// For tests of blends where only the cameras' turns count (anything but a light that travels
/// with the camera at one end): the ends' and the mix's views as default cameras turned to
/// those yaws, around the world's middle.
nonisolated extension Light {
    static func frames(cameraYaws: (a: Double, b: Double, mix: Double)) -> Frames {
        func frame(_ yaw: Double) -> Frame { Frame(camera: OrbitCamera(yaw: yaw), centre: .zero) }
        return (frame(cameraYaws.a), frame(cameraYaws.b), frame(cameraYaws.mix))
    }

    static func blend(_ a: Light, _ b: Light, _ t: Double,
                      cameraYaws: (a: Double, b: Double, mix: Double)) -> Light {
        blend(a, b, t, frames: frames(cameraYaws: cameraYaws))
    }
}

nonisolated extension Lighting {
    static func blend(_ a: Lighting, _ b: Lighting, _ t: Double,
                      cameraYaws: (a: Double, b: Double, mix: Double)) -> Lighting {
        blend(a, b, t, frames: Light.frames(cameraYaws: cameraYaws))
    }
}
