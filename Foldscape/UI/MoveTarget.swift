/// What a drag in the picture moves: the toolbar's Move picker (steps 21a, 23b). Light moves the
/// light the Light tab shows (`AppState.draggableLight`), as Option-drag always does; with a
/// headlight shown the drag moves the camera, which carries the headlight. Fractal (step 23c) turns
/// the whole fractal about its middle, and Shift-drag slides it (`AppState+PlacementMove`).
nonisolated enum MoveTarget: String, CaseIterable, Sendable {
    case camera, light, fractal

    var name: String {
        switch self {
        case .camera: "Camera"
        case .light: "Light"
        case .fractal: "Fractal"
        }
    }

    var systemImage: String {
        switch self {
        case .camera: "camera"
        case .light: "lightbulb"
        case .fractal: "cube.transparent"
        }
    }
}
