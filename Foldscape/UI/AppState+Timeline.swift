import AppKit

/// Moving the timeline's cursor. The cursor is a viewing choice: none of this is
/// saved or undone. The undoable key edits are in `AppState` beside the other edits.
extension AppState {
    /// The key before the cursor, or the start.
    func goToPreviousKey() { currentTime = timeline.previousKeyTime(before: currentTime) }

    /// The key after the cursor, or the end.
    func goToNextKey() { currentTime = timeline.nextKeyTime(after: currentTime) }

    func goToStart() { currentTime = 0 }

    func goToEnd() { currentTime = timeline.length }

    // MARK: Quick Loops, Close Loop, Duplicate & Stretch (step 57a)

    func canApplyQuickLoop(_ loop: Timeline.QuickLoop) -> Bool {
        !isPlaying && document.canApplyQuickLoop(loop)
    }

    /// Applies a 1-click Quick Loop (`Turntable 360°`, `4D Unfold 0°→360°`, `Color Flow 0→1`,
    /// or `A↔B Ping-Pong`) as one undo step, enables Loop, and returns the cursor to `0 s`.
    func applyQuickLoop(_ loop: Timeline.QuickLoop) {
        pause()
        let customView = usesCustomCamera ? shownScene.camera : nil
        commitMovingCamera()
        commitMovingLight()
        commitMovingPlacement()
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
        pause()
        var next = document
        guard next.timeline.closeLoop() else { return }
        clearUnkeyedPreview()
        applyDocument(next, actionName: "Close Loop")
        loops = true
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

    var canStretchKeys: Bool { !isPlaying && timeline.canStretchToLength }

    /// Proportionally rescales every key's timestamp so keys span `0...length` as one undo step.
    func stretchKeysToLength() {
        pause()
        var next = document
        guard next.timeline.stretchToLength() else { return }
        clearUnkeyedPreview()
        applyDocument(next, actionName: "Stretch Keys to Length")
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
        if showsLanes, lane.opens { openLanes.insert(lane) }
        selectedRow = KeyRow.showing(track, in: keyRows)
    }

    /// Whether the inspector shows only the rows that change in the clip: the switch is on and
    /// something does change (with nothing animated it would hide every row).
    var filtersInspector: Bool { showsOnlyAnimated && timeline.animatesAnything }

    /// The selected key: the selected row's key at the cursor, or else the All keys row's. The
    /// strip's key controls and Delete Key act on it.
    var keyAtCursor: Timeline.Moment? {
        timeline.moment(at: currentTime, in: selectedKeyRow.tracks)
    }

    /// `selectedRow` while it is shown and has a key at the cursor; All keys otherwise, so
    /// folding the lanes away or closing a lane never leaves a hidden row's key selected.
    var selectedKeyRow: KeyRow {
        guard selectedRow != .allKeys, keyRows.contains(selectedRow),
              timeline.momentIndex(at: currentTime, in: selectedRow.tracks) != nil else { return .allKeys }
        return selectedRow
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
        clearUnkeyedPreview()
        hoveredTimelineKey = nil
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
