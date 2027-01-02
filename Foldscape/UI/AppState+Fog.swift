import Foundation

extension AppState {
    /// Shows or hides the fog (step 25a) as one undo step. A fog kept half thinned by Keep Mix comes
    /// back whole when shown again.
    func setFogShown(_ shown: Bool) {
        change(\.lighting.fog, actionName: shown ? "Show Fog" : "Hide Fog") {
            $0.isShown = shown
            if shown { $0.amount = 1 }
        }
    }

    /// Switches the fog between world units and camera distances (step 88) as one undo step.
    /// Distance and Hug ground are rewritten for the camera as it stands, so the picture stays.
    func setFogScalesWithCamera(_ scales: Bool) {
        // As the picture's camera sees it, like `setLightPlacement`.
        pause()
        let cameraDistance = shownScene.camera.distance
        change(\.lighting.fog, actionName: scales ? "Scale Fog with Camera" : "Stop Scaling Fog with Camera") {
            $0 = $0.scalingWithCamera(scales, cameraDistance: cameraDistance)
        }
    }
}
