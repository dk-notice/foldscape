/// What a drag in the picture moves: the toolbar's Move picker (step 21a). The fractal (step 23b)
/// and extra lights (step 23) join later. Option-drag always moves the sun.
enum MoveTarget: String, CaseIterable {
    case camera, sun

    var name: String {
        switch self {
        case .camera: "Camera"
        case .sun: "Sun"
        }
    }

    var systemImage: String {
        switch self {
        case .camera: "camera"
        case .sun: "sun.horizon"
        }
    }
}
