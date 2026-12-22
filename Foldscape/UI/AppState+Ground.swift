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
    /// shape or its placement changed while measuring, it is measured again. Switching files,
    /// scrubbing the timeline or undoing cancels the queued probe so it never applies onto a
    /// different scene or key.
    private func placeGround(actionName: String, _ change: @escaping (inout Ground) -> Void) {
        guard !isMeasuringGround else { return }
        pause()
        let measured = shownScene
        guard let measureLowestPoint else {
            apply(change, lowest: nil, actionName: actionName)
            return
        }
        let startFile = fileURL
        let startTime = currentTime
        isMeasuringGround = true
        groundProbeTask = Task {
            defer {
                isMeasuringGround = false
                groundProbeTask = nil
            }
            var measured = measured
            var lowest = await measureLowestPoint(measured)
            guard !Task.isCancelled else { return }
            // The shape moved or changed meanwhile (a drag, playback): measure what is there now.
            for _ in 0..<3 where !Self.sameShape(shownScene, measured) {
                measured = shownScene
                lowest = await measureLowestPoint(measured)
                guard !Task.isCancelled else { return }
            }
            guard !Task.isCancelled, fileURL == startFile, Timeline.isSameMoment(currentTime, startTime) else { return }
            apply(change, lowest: Self.sameShape(shownScene, measured) ? lowest : nil, actionName: actionName)
        }
    }

    func cancelGroundProbe() {
        groundProbeTask?.cancel()
    }

    private func apply(_ change: (inout Ground) -> Void, lowest: Double?, actionName: String) {
        // Play may have been pressed while measuring.
        self.change(\.ground, actionName: actionName) {
            change(&$0)
            if let lowest { $0.height = lowest.clamped(to: Ground.heightRange) }
        }
    }

    private static func sameShape(_ a: SceneModel, _ b: SceneModel) -> Bool {
        a.fractal == b.fractal && a.placement == b.placement
    }
}
