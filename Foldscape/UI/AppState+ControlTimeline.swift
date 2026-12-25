import Foundation

/// The control channel's commands that read the timeline and direct it without changing a key
/// (step 65e): the structured readback (`timeline info`, `keys`, `key show`, `eval`) and the
/// transport and strip (`length`, `play`, `go`, `lane`, `zoom`, `preview`, `key select`). Each
/// calls what the strip's own control calls; the readback is `TimelineReadback`'s.
extension AppState {
    func performTimelineControl(_ command: ControlCommand) async throws -> String {
        switch command {
        case .timelineInfo:
            return try TimelineReadback.text(timelineInfo)

        case .keys(let row):
            let keys = (row?.tracks ?? Track.Name.allCases).flatMap { name in
                let track = timeline.track(name)
                return track.keys.indices.map { TimelineReadback.summary(ofKeyAt: $0, in: track) }
            }
            return try TimelineReadback.text(["length": timeline.length, "keys": keys])

        case .keyShow(let reference, let paths):
            let found = try reference.find(in: timeline)
            return try TimelineReadback.text([
                "row": found.row.referenceName,
                "time": found.time,
                "keys": try shownKeys(found, paths: paths),
            ])

        case .keySelect(let reference):
            let found = try reference.find(in: timeline)
            pause()
            currentTime = found.time
            let row = try showRow(found.row)
            selectedRow = row
            guard selectedKeyRow == row else {
                throw ControlError("couldn't select \(row.referenceName)@\(KeyReference.seconds(found.time))")
            }
            return "ok key select \(row.referenceName)@\(KeyReference.seconds(found.time))"

        case .keyEdit(let edit):
            return try TimelineReadback.text(try performKeyEdit(edit))

        case .evaluate(let time, let paths):
            guard time <= timeline.length else {
                throw ControlError("\(KeyReference.seconds(time)) s is past the clip's end (length \(KeyReference.seconds(timeline.length)) s)")
            }
            // The exact time with no snapping to a key, and neither tweaks not keyed, Custom
            // Camera nor the mixer: the scene a video's frame at that time is rendered from.
            let scene = try TimelineReadback.scene(document.playingScene(at: time))
            var reply: [String: Any] = ["time": time, "keyed": !timeline.isEmpty]
            if paths.isEmpty {
                reply["scene"] = scene
            } else {
                reply["values"] = try TimelineReadback.values(at: paths, in: scene)
            }
            return try TimelineReadback.text(reply)

        case .length(let seconds):
            guard let seconds else { return "length=\(KeyReference.seconds(timeline.length))" }
            setTimelineLength(seconds)
            let stored = timeline.length
            let note = stored == seconds ? "" : " (asked \(KeyReference.seconds(seconds)): it can't end before its last key)"
            return "ok length \(KeyReference.seconds(stored))\(note)"

        case .getTime:
            return "time=\(KeyReference.seconds(time(at: .now)))"

        case .play:
            guard canPlay else {
                throw ControlError(timeline.isEmpty ? "nothing to play: the timeline has no keys"
                                                    : "can't play while a render is running")
            }
            play()
            return "ok play from \(KeyReference.seconds(currentTime)) s"

        case .pause:
            pause()
            return "ok pause at \(KeyReference.seconds(currentTime)) s"

        case .loop(let on):
            setLoops(on)
            return "ok loop \(on ? "on" : "off")"

        case .cameraPath(let path):
            pause()
            setCameraPath(path)
            return "ok camera-path \(timeline.cameraPath.rawValue)"

        case .go(let target, let track):
            pause()
            switch (target, track) {
            case (.start, _): goToStart()
            case (.end, _): goToEnd()
            case (.prev, nil): goToPreviousKey()
            case (.next, nil): goToNextKey()
            case (_, let track?):
                let forward = target == .next
                let time = forward ? timeline.nextKeyTime(after: currentTime, in: [track])
                                   : timeline.previousKeyTime(before: currentTime, in: [track])
                guard time != nil else {
                    throw ControlError("no \(track.rawValue) key \(forward ? "after" : "before") \(KeyReference.seconds(currentTime)) s")
                }
                goToKey(of: track, forward: forward)
            }
            let onKey = timeline.moment(at: currentTime) != nil
            return "ok go \(target.rawValue) time=\(KeyReference.seconds(currentTime)) on-key=\(onKey)"

        case .lane(let open, let lane):
            if open { timelineView.openLanes.insert(lane) } else { timelineView.openLanes.remove(lane) }
            return "ok lane \(open ? "open" : "close") \(lane.rawValue) rows=\(keyRows.map(\.referenceName).joined(separator: ","))"

        case .zoom(let step):
            // Straight after `timeline on` the strip isn't built or measured yet: its closure
            // isn't there, or reads a ruler 0 points wide, which can't zoom.
            if workspace.showsTimeline { await Self.viewsUpdated() }
            guard let rulerZoom else {
                throw ControlError("the timeline strip isn't showing: 'timeline on' first")
            }
            let zoom = rulerZoom(step)
            await Self.viewsUpdated()
            return "ok zoom \(step.rawValue) zoom=\(String(format: "%.3g", zoom))"

        case .preview(let commit):
            let waiting = tracksWithTweaksNotKeyed
            let names = waiting.map(\.rawValue).joined(separator: ",")
            guard commit else {
                clearUnkeyedPreview()
                return waiting.isEmpty ? "ok preview discard (no tweak was waiting)" : "ok preview discard \(names)"
            }
            guard !waiting.isEmpty else {
                throw ControlError("no tweak is waiting to be keyed (they come from an edit between keys with Auto-Key off)")
            }
            addKey(inTracks: waiting, actionName: "Add Key")
            return "ok preview commit \(names) at \(KeyReference.seconds(currentTime)) s"

        default:
            throw ControlError("not a timeline command")
        }
    }

    /// One exact key edit (step 65f), as one undo step or refused whole, and what it stored.
    /// Unlike the strip's own edits it neither moves the cursor nor reads the selection.
    private func performKeyEdit(_ edit: KeyEdit) throws -> [String: Any] {
        // The strip's key edits drop a tweak not keyed (Auto-Key off) without a word; a script
        // is told instead, since it can't see one go.
        let waiting = tracksWithTweaksNotKeyed
        guard waiting.isEmpty else {
            throw ControlError("a tweak not keyed is waiting on \(waiting.map(\.rawValue).joined(separator: ", ")): "
                               + "'preview commit' or 'preview discard' first")
        }
        // Refused before it stops playback: an edit that can't be done changes nothing at all.
        if isPlaying { _ = try edit.applied(to: document, cursor: time(at: .now)) }
        pause()
        let before = document
        let outcome = try edit.applied(to: before, cursor: currentTime)
        let name: String
        switch edit {
        case .add(let row, _, _): name = row.addKeyName
        case .set: name = "Edit Key"
        case .move: name = "Move Key"
        case .copy: name = "Copy Key"
        case .delete: name = "Delete Key"
        case .clear(let row): name = row.clearName
        case .ease: name = "Change Easing"
        case .turns: name = "Change Turns"
        case .handle: name = "Edit Curve Handle"
        case .resetHandles: name = "Reset Curve Handles"
        }
        // Cameras are never undone: an edit that only changes the camera a key already holds
        // makes no undo step, as orbiting on that key makes none.
        let undoable = outcome.document.keepingCameras(of: before).withoutLiveCamera != before.withoutLiveCamera
        if undoable { applyDocument(outcome.document, actionName: name) }
        // `applyDocument` keeps the camera of every key that was already there; the ones this
        // edit set are written straight to their keys, as a drag in the Curve Editor's is.
        var withCameras = document
        for key in outcome.document.timeline.track(.camera).keys {
            _ = withCameras.timeline.setCamera(key.scene.camera, ofKeyID: key.id)
        }
        let setsCamera = withCameras != document
        if setsCamera { document = withCameras }
        if !outcome.removed.isEmpty { handBackLiveCamera(from: outcome.document) }
        // A selected row whose key left the cursor (deleted, or moved away) is selected no more.
        dropSelectionWithoutKey()

        let changed = document != before
        var reply: [String: Any] = [
            "edit": edit.verb,
            "row": outcome.row.referenceName,
            "changed": changed,
            "undo": changed && undoable ? name : NSNull(),
            "keys": outcome.keys.compactMap { stored -> [String: Any]? in
                let track = timeline.track(stored.track)
                guard let index = track.keys.firstIndex(where: { $0.id == stored.id }) else { return nil }
                var entry = TimelineReadback.summary(ofKeyAt: index, in: track)
                // The edit is done: a value that can't be read back is left out, not an error.
                if let paths = outcome.patchedPaths[stored.track],
                   let settings = try? TimelineReadback.settings(of: track.keys[index], in: stored.track) {
                    var values: [String: Any] = [:]
                    for path in paths {
                        if let value = try? TimelineReadback.values(at: [path], in: settings) {
                            values.merge(value) { _, new in new }
                        }
                    }
                    entry["values"] = values
                }
                return entry
            },
            "notes": outcome.notes + (!setsCamera ? [] : [
                undoable ? "a camera's values are not undone: undo leaves the camera this set on the key that was already there"
                         : "a camera's values are not undone: this made no undo step",
            ]),
        ]
        if !outcome.removed.isEmpty { reply["removed"] = outcome.removed }
        return reply
    }

    /// The tracks holding an edit made between keys with Auto-Key off: shown at the cursor, in
    /// no key, and so in no video.
    private var tracksWithTweaksNotKeyed: [Track.Name] {
        Track.Name.allCases.filter { unkeyedPreview[$0] != nil }
    }

    private var timelineInfo: [String: Any] {
        var tracks: [String: Any] = [:]
        for name in Track.Name.allCases {
            let keys = timeline.track(name).keys
            tracks[name.rawValue] = ["keys": keys.count, "times": keys.map(\.time)] as [String: Any]
        }
        // While playing the cursor is still where Play began: the time is the clock's, and no
        // key is selected (the strip hides its key controls then).
        let now = time(at: .now)
        let selection: Any = (isPlaying ? nil : keyAtCursor).map {
            ["row": selectedKeyRow.referenceName, "time": $0.time, "id": $0.id.uuidString.lowercased()] as [String: Any]
        } ?? NSNull()
        return [
            "length": timeline.length,
            "cameraPath": timeline.cameraPath.rawValue,
            "cursor": now,
            "onKey": timeline.moment(at: now) != nil,
            "playing": isPlaying,
            "loop": loops,
            "autoKey": autoKey,
            "tracks": tracks,
            "selection": selection,
            // What the window shows that a video won't: `eval` leaves all three out.
            "notInVideo": [
                "tweaksNotKeyed": tracksWithTweaksNotKeyed.map(\.rawValue),
                "customCamera": usesCustomCamera,
                "mixer": mixerApplies && mixer.isMixing,
            ] as [String: Any],
            "strip": [
                "showing": workspace.showsTimeline,
                "lanes": timelineView.showsLanes,
                "emptyLanes": timelineView.showsEmptyLanes,
                "openLanes": timelineView.openLanes.map(\.rawValue).sorted(),
                "rows": keyRows.map(\.referenceName),
                "curves": timelineView.showsCurveEditor,
                "curveParameter": activeCurveParameter.id,
                "zoom": rulerZoom.map { $0(nil) as Any } ?? NSNull(),
            ] as [String: Any],
        ]
    }

    /// Each found key with its settings, or with just the values at `paths`. On a row of
    /// several tracks a path belongs to one of them: each key gives the paths it holds, and a
    /// path none holds is an error.
    private func shownKeys(_ found: KeyReference.Found, paths: [String]) throws -> [[String: Any]] {
        var held = Set<String>()
        var firstError: Error?
        let keys = try found.keys.map { place -> [String: Any] in
            let track = timeline.track(place.track)
            var entry = TimelineReadback.summary(ofKeyAt: place.index, in: track)
            let settings = try TimelineReadback.settings(of: track.keys[place.index], in: place.track)
            guard !paths.isEmpty else {
                entry["settings"] = settings
                return entry
            }
            var values: [String: Any] = [:]
            for path in paths {
                do {
                    values.merge(try TimelineReadback.values(at: [path], in: settings)) { _, new in new }
                    held.insert(path)
                } catch {
                    firstError = firstError ?? error
                }
            }
            entry["values"] = values
            return entry
        }
        if let missing = paths.first(where: { !held.contains($0) }) {
            // One key: its own error says what is there instead.
            if found.keys.count == 1, let firstError { throw firstError }
            let tracks = found.keys.map(\.track.rawValue).joined(separator: ", ")
            throw ControlError("nothing at '\(missing)' in the keys there (\(tracks))")
        }
        return keys
    }

    /// Makes `row` one of the strip's rows, as a click on its key needs: the lanes shown, a
    /// two-track lane opened for one of its tracks. A lane of one track (Camera, Surface) is
    /// that track's row. Returns the row as the strip has it.
    private func showRow(_ row: KeyRow) throws -> KeyRow {
        var shown = row
        if case .track(let name) = row {
            let lane = Lane.showing(name)
            if lane.opens { timelineView.openLanes.insert(lane) } else { shown = .lane(lane) }
        }
        if shown != .allKeys { timelineView.showsLanes = true }
        guard keyRows.contains(shown) else {
            throw ControlError("the strip has no \(row.referenceName) row to select")
        }
        return shown
    }
}
