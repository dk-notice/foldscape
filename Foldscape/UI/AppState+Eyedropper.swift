import Foundation

/// The gradient ramp's eyedropper (step 70b-2): what the pointer over the picture shows on the
/// ramp, and what a click there does. `ViewportView` sends the mouse here; the control channel
/// sends the same calls (`eyedropper at`, `eyedropper pick`).
extension AppState {
    /// What a click with the eyedropper did.
    enum EyedropperPick: Equatable {
        /// The gradient colors nothing there (sky, ground, a tinted patch, a debug view).
        case nothing
        /// A stop already sits there: it is lit up on the fractal. The stop's index.
        case found(Int)
        /// A new stop was added there, in the color the ramp already had: the new stop's index.
        case added(Int)
        /// The ramp already has as many stops as it can hold.
        case full
    }

    /// A click this near an existing stop, as a share of the ramp's length, finds that stop
    /// instead of adding another on top of it: about 5 points of the bar at its usual width.
    static let eyedropperStopSlack = 0.02

    /// Where along the gradient ramp the picture's surface at an image point (0…1 across and
    /// down) gets its color, 0…1; nil where the gradient colors nothing.
    func rampPosition(atImageX x: Double, y: Double) -> Double? {
        guard let value = readDriverValue?(x, y) else { return nil }
        return GradientRamp.barPosition(ofDriver: value, material: scene.material.clamped()).u
    }

    /// The eyedropper's click at an image point: lights up the stop that sits where that
    /// surface gets its color, or adds one there (always, with `forcingNew`). One undo step.
    @discardableResult
    func pickGradientStop(atImageX x: Double, y: Double, forcingNew: Bool) -> EyedropperPick {
        // The value under the pointer is the picture's, the ramp the scene's at the cursor:
        // paused, they are the same moment. (Playing, the cursor is where Play was pressed.)
        pause()
        guard let position = rampPosition(atImageX: x, y: y) else {
            viewport.showNotice("No gradient color under the pointer")
            return .nothing
        }
        let material = scene.material.clamped()
        if !forcingNew, let near = Self.stop(near: position, in: material) {
            viewport.highlightedStop = near
            viewport.showNotice("Gradient Color \(near + 1)")
            return .found(near)
        }
        guard material.gradientCount < Material.gradientCountRange.upperBound else {
            viewport.showNotice("Maximum \(Material.gradientCountRange.upperBound) gradient colors")
            return .full
        }
        var added: Int?
        change(\.material, actionName: "Add Gradient Color") { added = $0.insertGradientStop(at: position) }
        guard let added else { return .full }
        viewport.highlightedStop = added
        viewport.showNotice("Added Gradient Color \(added + 1) at \(Int((position * 100).rounded()))%")
        return .added(added)
    }

    /// The stop nearest `position` along the ramp, if within `eyedropperStopSlack`. A Wrap ramp
    /// is a loop, so its two ends are neighbors.
    static func stop(near position: Double, in material: Material) -> Int? {
        let material = material.clamped()
        var best: (index: Int, distance: Double)?
        for index in 0..<material.gradientCount {
            var distance = abs(material.gradientPositions[index] - position)
            if !material.gradientClamp { distance = min(distance, 1 - distance) }
            if distance <= eyedropperStopSlack, distance < (best?.distance ?? .infinity) {
                best = (index, distance)
            }
        }
        return best?.index
    }

    // MARK: The Material Mask's eyedropper (step 70e-2)

    /// The eyedropper's click at an image point: centers the Material Mask's band on the value
    /// its pattern has there, so every point with a like value joins the band. One undo step.
    /// False where there is no fractal under the point, or with the mask off.
    @discardableResult
    func centerMaskBand(atImageX x: Double, y: Double) -> Bool {
        pause()  // as `pickGradientStop`
        guard scene.material.mask.isEnabled, let value = readMaskValue?(x, y) else {
            viewport.showNotice("No fractal under the pointer")
            return false
        }
        let position = value.clamped(to: MaterialMask.positionRange)
        set(\.material.mask.position, to: position, actionName: "Change Mask Position")
        viewport.showNotice("Mask Position \(position.formatted(.number.precision(.fractionLength(3))))")
        return true
    }
}
