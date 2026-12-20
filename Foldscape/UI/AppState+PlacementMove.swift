import Foundation

/// Turning and sliding the fractal with a drag in the picture (Move: Fractal, step 23c), the way
/// `AppState+LightMove` swings a light: the placement goes into `movingPlacement`, which the
/// renderer reads each frame but SwiftUI doesn't observe, and is written into the scene once, as
/// one undo step ("Move Fractal"), when the drag ends.
extension AppState {
    /// Turns the fractal about its middle by a drag in degrees, along the picture's directions.
    func turnFractal(right: Double, up: Double) {
        pause()
        let scene = scene
        movingPlacement = scene.placement.turned(right: right, up: up, seenFrom: shownScene.camera)
        onViewportNeedsRedraw?()
    }

    /// Slides the fractal across the picture by fractions of the picture's height.
    func slideFractal(rightFraction: Double, upFraction: Double) {
        pause()
        let scene = scene
        movingPlacement = scene.placement.slid(rightFraction: rightFraction, upFraction: upFraction,
                                               seenFrom: shownScene.camera)
        onViewportNeedsRedraw?()
    }

    func commitMovingPlacement() {
        guard let placement = movingPlacement else { return }
        movingPlacement = nil  // so `set` compares against the placement before the drag
        set(\.placement, to: placement, actionName: "Move Fractal")
    }
}
