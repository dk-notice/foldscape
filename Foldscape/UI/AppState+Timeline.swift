import Foundation

/// The timeline's cursor and its whole-timeline actions. Moving the cursor is a viewing choice,
/// neither saved nor undone; Quick Loops, Close Loop, Duplicate, Stretch and the Curve Editor's
/// edits are each one undo step. Adding, moving and deleting single keys is in `AppState+Keys`.
extension AppState {
    /// The key before the cursor, or the start.
    func goToPreviousKey() { currentTime = timeline.previousKeyTime(before: currentTime) }

    /// The key after the cursor, or the end.
    func goToNextKey() { currentTime = timeline.nextKeyTime(after: currentTime) }

    func goToStart() { currentTime = 0 }

    func goToEnd() { currentTime = timeline.length }

    // MARK: Quick Loops, Close Loop, Duplicate & Stretch (step 57a)

    func canApplyQuickLoop(_ loop: Timeline.QuickLoop) -> Bool {
        // Only the mixer decides it. Not `document`: a menu asks (`AppState.keysOnly`).
        !isPlaying && SceneDocument(mixer: mixer).canApplyQuickLoop(loop)
    }

    /// Applies a 1-click Quick Loop (`Turntable 360°`, `4D Unfold 0°→360°`, `Color Flow 0→1`,
    /// or `A↔B Ping-Pong`) as one undo step, enables Loop, and returns the cursor to `0 s`.
    func applyQuickLoop(_ loop: Timeline.QuickLoop) {
        pause()
        let customView = usesCustomCamera ? shownScene.camera : nil
        commitMoves()
        var base = scene
        if loop == .turntable360, let customView {
            base.camera = customView
            setCustomCamera(false)
        }
        var next = document
        guard next.applyQuickLoop(loop, baseScene: base) else { return }
        clearUnkeyedPreview()
        applyDocument(next, actionName: loop.undoActionName)
        loops = true
        currentTime = 0
    }

    var canCloseLoop: Bool { !isPlaying && timeline.canCloseLoop }

    /// Copies Key 1's settings of every keyed track to the end (`length`) as one undo step and
    /// enables Loop so the animation repeats seamlessly.
    func closeLoop() {
        if editTimeline("Close Loop", { $0.timeline.closeLoop() }) { loops = true }
    }

    /// Changes the timeline as one undo step, if `change` says it changed anything. Not
    /// `editUndoable`: that one would clear the unkeyed preview even when nothing changed.
    @discardableResult
    private func editTimeline(_ actionName: String, _ change: (inout SceneDocument) -> Bool) -> Bool {
        pause()
        var next = document
        guard change(&next) else { return false }
        clearUnkeyedPreview()
        applyDocument(next, actionName: actionName)
        return true
    }

    var canDuplicateKey: Bool {
        guard !isPlaying, let key = keyAtCursor,
              let i = timeline.index(of: key.id, in: selectedKeyRow.tracks) else { return false }
        return timeline.duplicateTargetTime(forMomentAt: i, in: selectedKeyRow.tracks) != nil
    }

    /// Duplicates key `id` in `row` to a clean nearby time as one undo step and selects the copy.
    func duplicateKey(id: Timeline.Moment.ID, in row: KeyRow = .allKeys) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        var next = document
        guard let newTime = next.timeline.duplicateMoment(at: i, in: row.tracks) else { return }
        clearUnkeyedPreview()
        applyDocument(next, actionName: "Duplicate Key")
        currentTime = newTime
        if keyRows.contains(row) { selectedRow = row }
    }

    /// Duplicates the currently selected key (`keyAtCursor`) on its row.
    func duplicateSelectedKey() {
        guard let key = keyAtCursor else { return }
        duplicateKey(id: key.id, in: selectedKeyRow)
    }

    var canStretchKeys: Bool {
        // From the kept list: merging every track's keys again at each redraw grew with the clip.
        !isPlaying && timeline.canStretchToLength(moments: moments(in: Track.Name.allCases))
    }

    /// Proportionally rescales every key's timestamp so keys span `0...length` as one undo step.
    func stretchKeysToLength() {
        editTimeline("Stretch Keys to Length") { $0.timeline.stretchToLength() }
    }

    /// An inspector heading's ◀ or ▶: `track`'s key before or after the cursor,
    /// selected in the strip so the tint and the key controls act on that track.
    func goToKey(of track: Track.Name, forward: Bool) {
        let time = forward ? timeline.nextKeyTime(after: currentTime, in: [track])
                           : timeline.previousKeyTime(before: currentTime, in: [track])
        guard let time else { return }
        currentTime = time
        select(track)
    }

    /// A heading's hollow ◆: a key in `track` at the cursor, selected like a jump's.
    func addKey(of track: Track.Name) {
        addKey(in: .track(track))
        select(track)
    }

    /// Selects `track`'s row at the cursor. A closed lane of two tracks is opened first: its
    /// mark stands for both tracks' keys, so Delete Key there would delete the other one's too.
    /// With the lanes folded away the All keys row is all there is.
    private func select(_ track: Track.Name) {
        let lane = Lane.showing(track)
        if timelineView.showsLanes, lane.opens { timelineView.openLanes.insert(lane) }
        selectedRow = KeyRow.showing(track, in: keyRows)
    }

    /// Whether the inspector shows only the rows that change in the clip: the switch is on and
    /// something does change (with nothing animated it would hide every row).
    var filtersInspector: Bool { workspace.showsOnlyAnimated && timeline.animatesAnything }

    /// The selected key: the selected row's key at the cursor, or else the All keys row's. The
    /// strip's key controls and Delete Key act on it.
    var keyAtCursor: Timeline.Moment? {
        // Looked up in the row's kept list (the same moments `Timeline.moment(at:in:)` would
        // merge again from every key, at each redraw).
        moments(in: selectedKeyRow.tracks).first { Timeline.isSameMoment($0.time, currentTime) }
    }

    /// `selectedRow` while it is shown (or while the Curve Editor is open) and has a key at the
    /// cursor; All keys otherwise, so folding the lanes away or closing a lane never leaves a
    /// hidden row's key selected.
    var selectedKeyRow: KeyRow {
        guard selectedRow != .allKeys else { return .allKeys }
        let rowVisible = timelineView.showsCurveEditor || keyRows.contains(selectedRow)
        guard rowVisible, timeline.momentIndex(at: currentTime, in: selectedRow.tracks) != nil else { return .allKeys }
        return selectedRow
    }

    // MARK: Spline Curve Editor (step 57b)

    /// Currently plotted parameter in the Spline Curve Editor: the user's explicit selection if
    /// still valid, else the first animated numeric parameter, else `Scale`.
    var activeCurveParameter: CurveParameter {
        if let id = timelineView.selectedCurveParameterID, let picked = CurveParameter.parameter(id: id) {
            return picked
        }
        if let firstAnimated = animatedCurveParameters.first {
            return firstAnimated
        }
        return CurveParameter.parameter(id: "fractal.scale") ?? CurveParameter.standard[0]
    }

    var canSmoothTangents: Bool {
        !isPlaying && timeline.canSmoothTangents(for: activeCurveParameter)
    }

    var canInitCurveKeys: Bool {
        !isPlaying && timeline.canInitKeys(for: activeCurveParameter.track)
    }

    /// Smooths cubic Bézier handles along `parameter`'s track using Fritsch–Butland monotone slopes
    /// as one undo step.
    func smoothTangents(for parameter: CurveParameter? = nil) {
        let param = parameter ?? activeCurveParameter
        editTimeline("Smooth Tangents") { $0.timeline.smoothTangents(for: param) }
    }

    /// Ensures `parameter`'s track has keys at `0 s` and `length` using current values at each end
    /// (preserving middle keys), as one undo step.
    func initCurveKeys(for parameter: CurveParameter? = nil) {
        let param = parameter ?? activeCurveParameter
        // `liveScene` is read inside: `editTimeline` pauses first, which can commit a move into it.
        editTimeline("Init Keys [0,1]") { $0.timeline.initKeys(for: param.track, over: self.liveScene) }
    }

    /// Moves a key horizontally (time) and/or vertically (`parameter` value) in the Curve Editor.
    /// Intended for use inside `beginEditDrag()` / `endEditDrag(actionName:)` so a full drag is
    /// one undo step. Camera value changes update the Camera key directly without touching undo
    /// (matching Foldscape's camera-undo rule), while retiming and all other tracks stay undoable.
    /// Returns the actual clamped timestamp of the key after the edit.
    @discardableResult
    func editCurveKey(
        id: UUID,
        parameter: CurveParameter,
        toTime targetTime: Double?,
        value targetValue: Double?,
        cursorFollows: Bool
    ) -> Double? {
        pause()
        clearUnkeyedPreview()
        let trackName = parameter.track
        var next = document
        var finalTime: Double?

        if let targetTime, let momentIndex = next.timeline.index(of: id, in: [trackName]) {
            finalTime = next.timeline.retimeMoment(at: momentIndex, in: [trackName], to: targetTime)
        }
        if let targetValue {
            next.timeline.setKeyValue(targetValue, of: parameter, keyID: id)
        }

        if trackName == .camera {
            // Apply any time change through undo, then write the camera value directly so
            // `keepingCameras(of:)` preserves the vertically dragged camera parameter.
            if targetTime != nil {
                applyDocument(next, actionName: "Edit Curve Key")
            }
            if let key = next.timeline.track(.camera).keys.first(where: { $0.id == id }) {
                var updated = document
                _ = updated.timeline.setCamera(key.scene.camera, ofKeyID: id)
                document = updated
            }
        } else {
            applyDocument(next, actionName: "Edit Curve Key")
        }

        if cursorFollows {
            if let finalTime { currentTime = finalTime }
            selectedRow = .track(trackName)
        }
        return timeline.track(trackName).keys.first(where: { $0.id == id })?.time
    }

    /// Updates one cubic Bézier timing handle on key `id` of `trackName` (grouped into one undo
    /// step during a handle drag via `beginEditDrag` / `endEditDrag`).
    func setCurveHandle(
        ofKeyID id: UUID,
        in trackName: Track.Name,
        inHandle: CurveHandle?? = nil,
        outHandle: CurveHandle?? = nil
    ) {
        pause()
        clearUnkeyedPreview()
        var next = document
        guard next.timeline.setHandles(ofKeyID: id, in: trackName, inHandle: inHandle, outHandle: outHandle) else { return }
        applyDocument(next, actionName: "Edit Curve Handle")
    }

    /// Inserts a key on `parameter.track` at `time` (double-click on the curve canvas), sets
    /// `parameter` to `value`, and selects the new key as one undo step.
    func addCurveKey(at time: Double, value: Double, parameter: CurveParameter) {
        pause()
        clearUnkeyedPreview()
        let trackName = parameter.track
        var next = document
        var keyScene = next.scene(at: time)
        parameter.set(&keyScene, value)
        keyScene = keyScene.clamped()
        let placedTime = next.addKey(keyScene, at: time, in: [trackName])
        applyDocument(next, actionName: KeyRow.track(trackName).addKeyName)
        if trackName == .camera, let k = next.timeline.track(.camera).keyIndex(at: placedTime) {
            let keyID = next.timeline.track(.camera).keys[k].id
            var updated = document
            _ = updated.timeline.setCamera(keyScene.camera, ofKeyID: keyID)
            document = updated
        }
        currentTime = placedTime
        selectedRow = .track(trackName)
    }
}

// MARK: Playback

extension AppState {
    var isPlaying: Bool { playback != nil }
    /// Something to play, and no final render running: it pauses whenever the window previews,
    /// and playing previews non-stop.
    var canPlay: Bool { !timeline.isEmpty && !isRendering }

    /// The time on the timeline at `instant`: the cursor when paused; while playing, the monotonic
    /// clock's elapsed time since Play, wrapping round at the end when looping and stopping there
    /// otherwise.
    func time(at instant: ContinuousClock.Instant) -> Double {
        playback?.time(at: instant, length: timeline.length, loops: loops) ?? currentTime
    }

    /// Turning Loop on or off while playing carries on from the same picture.
    func setLoops(_ loops: Bool) {
        let wasPlaying = isPlaying
        pause()
        self.loops = loops
        if wasPlaying { play() }
    }

    func togglePlayback() {
        if isPlaying { pause() } else { play() }
    }

    /// Plays from the cursor; from the start if the cursor is at the end.
    func play() {
        guard canPlay, !isPlaying else { return }
        FileMenu.endTyping()  // a box being typed in sends its value first
        // A camera still on its way into the scene (a mouse wheel's move waits a quarter second)
        // is written first: written once the clip plays, it would pause it and be dropped.
        commitMoves()
        clearUnkeyedPreview()
        timelineView.hoveredKey = nil
        if currentTime >= timeline.length - Timeline.minimumGap { currentTime = 0 }
        let run = Playback(startTime: currentTime, startInstant: .now)
        playback = run
        guard !loops else { return }
        // Stop at the end. Only this run: a pause and a new Play make a different one.
        let remaining = timeline.length - currentTime
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard let self, self.playback == run else { return }
            self.playback = nil
            self.currentTime = self.timeline.length
        }
    }

    /// Stops where the picture is: the cursor lands on the time shown.
    func pause() {
        guard isPlaying else { return }
        let time = time(at: .now)
        playback = nil
        currentTime = time
    }
}
