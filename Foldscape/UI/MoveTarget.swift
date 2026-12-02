/// What a drag in the picture moves: the toolbar's Move picker (steps 21a, 23b). Light moves the
/// light the Light tab shows (`AppState.draggableLight`), as Option-drag always does; with a
/// headlight shown the drag moves the camera, which carries the headlight. The fractal joins in 23c.
enum MoveTarget: String, CaseIterable {
    case camera, light

    var name: String {
        switch self {
        case .camera: "Camera"
        case .light: "Light"
        }
    }

    var systemImage: String {
        switch self {
        case .camera: "camera"
        case .light: "lightbulb"
        }
    }
}
