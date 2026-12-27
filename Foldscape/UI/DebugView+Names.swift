/// Menu order and on-screen wording for the debug views. The enum itself lives in
/// SharedTypes.h, because the shader switches on it.
extension DebugView {
    /// Written out because Swift can't synthesise this for an enum imported from C.
    /// `.focusProbe` is left out: it's the renderer's measurement, not something to look at.
    static let allCases: [DebugView] = [.shaded, .normals, .steps, .depth, .distance, .albedo, .motion, .mask]

    var name: String {
        switch self {
        case .shaded: "Shaded"
        case .normals: "Normals"
        case .steps: "Steps"
        case .depth: "Depth"
        case .distance: "Distance Estimate"
        case .albedo: "Albedo"
        case .motion: "Motion"
        case .mask: "Material Mask"
        case .focusProbe: "Focus Probe"
        }
    }

    /// How to read the colours.
    var key: String {
        switch self {
        case .shaded: "path traced: sun, sky, bounced light · ⌘2–⌘7 for debug views"
        case .normals: "facing: red +x · green +y · blue +z"
        case .steps: "purple 1 → yellow 256 steps (log scale) · green: ran out"
        case .depth: "white: 0.7× the target distance → black: 1.4×"
        case .distance: "slice through the target · orange outside · blue inside · white: surface"
        case .albedo: "surface color without light (the denoiser's guide) · sky as seen"
        case .motion: "move since last frame: red →, green ↓, full at 16 pixels · gray: still"
        case .mask: "Surface → Material Mask: black base finish → white accent finish"
        case .focusProbe: "internal: distance to the surface under a double-click"
        }
    }

    /// The shared colours for a miss and for the camera inside the shape, where this view uses them.
    var footnote: String? {
        switch self {
        case .shaded: "dark red: camera inside"
        case .normals, .steps, .depth: "dark gray: missed · dark red: camera inside"
        case .albedo: "dark red: camera inside"
        case .mask: "dark blue: not the fractal"
        case .motion, .focusProbe: nil
        case .distance: nil  // the slice shows inside as blue, and has no misses
        }
    }
}
