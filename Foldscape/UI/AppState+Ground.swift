/// Show Ground and Touch Shape (step 24b): both put the ground at the shape's lowest point, as
/// the picture shows it (mixed or not), so it touches the shape without cutting into it. The
/// renderer measures it (`Renderer.lowestPoint`, a GPU job of a few milliseconds); the change is
/// one undo step, made when the answer arrives.
extension AppState {
    func setGroundShown(_ shown: Bool) {
        guard shown else {
            set(\.ground.isShown, to: false, actionName: "Hide Ground")
            return
        }
        placeGround(actionName: "Show Ground") {
            $0.isShown = true
            $0.amount = 1  // a ground kept half dissolved (Keep Mix) comes back whole
        }
    }

    /// The ground back under the shape, after the fractal moved or changed.
    func touchShape() {
        placeGround(actionName: "Touch Shape") { _ in }
    }

    /// Applies `change` to the edited scene's ground with its height at the shape's lowest point.
    /// If the shape can't be measured (none in sight, or no renderer) the height stays; if the
    /// shape or its placement changed while measuring, the out-of-date height is dropped.
    private func placeGround(actionName: String, _ change: @escaping (inout Ground) -> Void) {
        guard !isMeasuringGround else { return }
        pause()
        let measured = shownScene
        guard let measureLowestPoint else {
            apply(change, lowest: nil, actionName: actionName)
            return
        }
        isMeasuringGround = true
        Task {
            let lowest = await measureLowestPoint(measured)
            isMeasuringGround = false
            let current = shownScene.fractal == measured.fractal && shownScene.placement == measured.placement
            apply(change, lowest: current ? lowest : nil, actionName: actionName)
        }
    }

    private func apply(_ change: (inout Ground) -> Void, lowest: Double?, actionName: String) {
        var ground = scene.ground
        change(&ground)
        if let lowest { ground.height = lowest.clamped(to: Ground.heightRange) }
        set(\.ground, to: ground, actionName: actionName)
    }
}
