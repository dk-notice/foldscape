import Foundation

/// Edits to single keys of the timeline (step 12d), each one undo step: adding, deleting, clearing
/// a row, moving a key, its easing, turns and handles, the camera path and the length.
/// Whole-timeline actions, moving the cursor and playback are in `AppState+Timeline`; the rule for where a scene
/// edit goes (a key, a new key, the unkeyed preview) is in `AppState` itself.
extension AppState {
    /// A key in every track (All keys) or in `row`'s tracks at the cursor, holding the scene
    /// as it is there (camera included, plus any unkeyed preview tweaks). On a moment those tracks
    /// all key already: nothing (unless unkeyed preview tweaks are waiting for those tracks).
    func addKey(in row: KeyRow = .allKeys) {
        addKey(inTracks: row.tracks, actionName: row.addKeyName)
    }

    /// The same for any tracks, a row's or not: the control channel's `preview commit` keys
    /// just the tracks with a tweak waiting.
    func addKey(inTracks tracks: [Track.Name], actionName: String) {
        pause()
        let hasPendingPreview = tracks.contains { unkeyedPreview[$0] != nil }
        guard document.canAddKey(at: currentTime, in: tracks) || hasPendingPreview else { return }
        var next = document
        // The picture without the mix: keys hold scenes, the mixer stays a tool (Keep Mix first).
        let time = next.addKey(scene, at: currentTime, in: tracks)
        clearUnkeyedPreview(of: tracks)
        applyDocument(next, actionName: actionName)
        // Right beside a neighbour the key lands a little further on: keep the cursor on it.
        currentTime = time
    }

    /// Deletes the keys of that moment, in every track (All keys) or in `row`'s. A track left
    /// without keys leaves its settings in the live scene, so the picture stays.
    func deleteKey(id: Timeline.Moment.ID, in row: KeyRow = .allKeys) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        var next = document
        next.deleteKey(at: i, in: row.tracks)
        clearUnkeyedPreview()
        applyDocument(next, actionName: "Delete Key")
        handBackLiveCamera(from: next)
        dropSelectionWithoutKey()
    }

    /// A selected row whose key at the cursor is gone is no longer selected, so it doesn't come
    /// back unclicked when a key of that row appears there again.
    func dropSelectionWithoutKey() {
        if selectedKeyRow == .allKeys { selectedRow = .allKeys }
    }

    /// Delete Key in the menu: the selected key (`keyAtCursor`).
    func deleteSelectedKey() {
        guard let key = keyAtCursor else { return }
        deleteKey(id: key.id, in: selectedKeyRow)
    }

    /// Removes every key of a lane's or track's row, leaving its settings as they are at the
    /// cursor (the picture doesn't jump).
    func clear(_ row: KeyRow) {
        pause()
        var next = document
        next.clearTracks(row.tracks, at: currentTime)
        clearUnkeyedPreview()
        applyDocument(next, actionName: row.clearName)
        handBackLiveCamera(from: next)
        dropSelectionWithoutKey()
    }

    /// Moves a key along the ruler (it stops short of its neighbours in the same tracks): every
    /// track's key at that moment (All keys) or `row`'s. The cursor goes with it when it was
    /// on that key, so the inspector keeps editing it. Use during a drag like a slider
    /// (`beginEditDrag` / `endEditDrag`): one drag is one undo step. A drag passes `cursorFollows`
    /// as it was when the drag began: decided afresh, a key dragged through the cursor would pick
    /// it up and carry it off.
    func retimeKey(id: Timeline.Moment.ID, in row: KeyRow = .allKeys, to time: Double, cursorFollows: Bool? = nil) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        let old = timeline.moments(in: row.tracks)[i].time
        let followsCursor = cursorFollows ?? Timeline.isSameMoment(currentTime, old)
        var new = old
        clearUnkeyedPreview()
        editUndoable("Move Key") { new = $0.timeline.retimeMoment(at: i, in: row.tracks, to: time) }
        if followsCursor {
            let selected = selectedRow
            currentTime = new
            selectedRow = selected
        }
    }

    /// Clears custom cubic Bézier timing handles on key `id` in `row` without changing its easing.
    func resetCurveHandles(ofKey id: Timeline.Moment.ID, in row: KeyRow = .allKeys) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        let time = timeline.moments(in: row.tracks)[i].time
        var next = document
        var changed = false
        for name in row.tracks {
            if let k = next.timeline.track(name).keyIndex(at: time) {
                let keyID = next.timeline.track(name).keys[k].id
                if next.timeline.setHandles(ofKeyID: keyID, in: name, inHandle: .some(nil), outHandle: .some(nil)) {
                    changed = true
                }
            }
        }
        guard changed else { return }
        clearUnkeyedPreview()
        applyDocument(next, actionName: "Reset Curve Handles")
    }

    func setEasing(_ easing: Timeline.Easing, ofKey id: Timeline.Moment.ID, in row: KeyRow = .allKeys) {
        pause()
        guard let i = timeline.index(of: id, in: row.tracks) else { return }
        editUndoable("Change Easing") { $0.timeline.setEasing(easing, ofMomentAt: i, in: row.tracks) }
    }

    /// Whole turns on the way to the next key, for a Camera or Shape lane's key or a
    /// Placement track's: the camera's orbit, or the shape about the up axis.
    func setTurns(_ turns: Int, ofKey id: Timeline.Moment.ID, in row: KeyRow) {
        pause()
        guard let i = turningMoment(of: id, in: row) else { return }
        editUndoable("Change Turns") { $0.timeline.setTurns(turns, ofMomentAt: i, in: row.tracks) }
    }

    /// The index of key `id` in `row` (the key at the cursor when nil) if it can take turns: a
    /// row that takes turns (`KeyRow.takesTurns`), a track that turns, a key after it.
    func turningMoment(of id: Timeline.Moment.ID?, in row: KeyRow) -> Int? {
        guard row.takesTurns,
              let i = id.map({ timeline.index(of: $0, in: row.tracks) }) ?? timeline.momentIndex(at: currentTime, in: row.tracks),
              timeline.canTurn(momentAt: i, in: row.tracks) else { return nil }
        return i
    }

    /// Whether the selected key can take turns.
    var canSetTurns: Bool { !isPlaying && turningMoment(of: nil, in: selectedKeyRow) != nil }

    /// The selected key's turns, 0 when it can't turn.
    var turnsAtCursor: Int {
        let row = selectedKeyRow
        guard row.takesTurns, let i = timeline.momentIndex(at: currentTime, in: row.tracks) else { return 0 }
        return timeline.turns(ofMomentAt: i, in: row.tracks)
    }

    /// Straight or smooth camera travel through the keys.
    func setCameraPath(_ path: Timeline.CameraPath) {
        editUndoable("Change Camera Path") { $0.timeline.cameraPath = path }
    }

    /// The animation's length in seconds (never shorter than its last key).
    func setTimelineLength(_ length: Double) {
        editUndoable("Change Length") { $0.timeline.length = length }
    }
}
