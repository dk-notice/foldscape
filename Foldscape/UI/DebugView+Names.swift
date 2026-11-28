/// Menu order and on-screen wording for the debug views. The enum itself lives in
/// SharedTypes.h, because the shader switches on it.
extension DebugView {
    /// Written out because Swift can't synthesise this for an enum imported from C.
    static let allCases: [DebugView] = [.shaded, .normals, .steps, .depth, .distance]

    var name: String {
        switch self {
        case .shaded: "Shaded"
        case .normals: "Normals"
        case .steps: "Steps"
        case .depth: "Depth"
        case .distance: "Distance Estimate"
        }
    }

    /// How to read the colours.
    var key: String {
        switch self {
        case .shaded: "sun, soft shadows, sky fill, occlusion · ⌘2–⌘5 for debug views"
        case .normals: "facing: red +x · green +y · blue +z"
        case .steps: "purple 1 → yellow 256 steps (log scale) · green: ran out"
        case .depth: "white: 0.7× the target distance → black: 1.4×"
        case .distance: "slice through the target · orange outside · blue inside · white: surface"
        }
    }

    /// The shared colours for a miss and for the camera inside the shape, where this view uses them.
    var footnote: String? {
        switch self {
        case .shaded: "dark red: camera inside"
        case .normals, .steps, .depth: "dark grey: missed · dark red: camera inside"
        case .distance: nil  // the slice shows inside as blue, and has no misses
        }
    }
}
