import Foundation

/// Everything a scene file holds: the scene, the mixer and the timeline, with the rules for where
/// an edit goes and what undo puts back (step 35). `AppState` keeps the cursor, playback and the
/// undo manager; it asks this type what each edit does, so the rules can be tested without them.
///
/// With an empty timeline the picture is `liveScene`. With keys, the keys hold the scenes and
/// `liveScene` waits (its camera is still the window's view if every key goes).
///
/// Cameras are where you look, not part of the picture's content, so undo never moves them:
/// `withoutLiveCamera` is what undo records, and `keepingCameras(of:)` is how a recorded state
/// comes back. Keys hold cameras too; a key that comes back with undo brings its own.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct SceneDocument: Equatable {
    var liveScene = SceneModel()
    var mixer = Mixer()
    var timeline = Timeline()

    // MARK: The scene at the cursor

    /// The key at `time`, if any: the one an edit there changes.
    func keyIndex(at time: Double) -> Int? { timeline.keyIndex(at: time) }

    /// There are keys, and none at `time`: the picture is their blend, and an edit adds a key.
    func isBetweenKeys(at time: Double) -> Bool { !timeline.isEmpty && keyIndex(at: time) == nil }

    /// The scene an edit at `time` starts from: the live scene without keys, the key at `time`,
    /// or between keys their blend there.
    func scene(at time: Double) -> SceneModel {
        guard !timeline.isEmpty else { return liveScene }
        if let i = keyIndex(at: time) { return timeline.keys[i].scene }
        return timeline.scene(at: time) ?? liveScene
    }

    // MARK: Edits

    /// This document with `edited` as the scene at `time`: written into the live scene (no keys),
    /// into the key at `time`, or as a new key at `time` (between keys).
    func editing(_ edited: SceneModel, at time: Double) -> SceneDocument {
        var next = self
        if timeline.isEmpty {
            next.liveScene = edited
        } else if let i = keyIndex(at: time) {
            next.timeline.setScene(edited, ofKeyAt: i)
        } else {
            next.timeline.addKey(edited, at: time)
        }
        return next
    }

    /// Adds a key at `time` holding `scene` (the scene there, camera included). Returns the key's
    /// index: right beside a neighbour it lands a little further on. On a key it replaces its scene.
    @discardableResult
    mutating func addKey(_ scene: SceneModel, at time: Double) -> Int {
        timeline.addKey(scene, at: time)
    }

    /// Removes key `index`. Deleting the last key makes its scene, camera included, the live
    /// scene, so the picture stays where it was.
    mutating func deleteKey(at index: Int) {
        let deleted = timeline.keys[index].scene
        timeline.removeKey(at: index)
        if timeline.isEmpty { liveScene = deleted }
    }

    // MARK: Undo

    /// What undo records and compares: everything but the live scene's camera, which is put
    /// aside as the default one, so two states that differ only in the view are equal. A part
    /// added to `SceneModel` is undone without being named here (step 27d).
    var withoutLiveCamera: SceneDocument {
        var document = self
        document.liveScene.camera = OrbitCamera()
        return document
    }

    /// `self` (a state undo or an edit brings) with the cameras of `current`, the document as it
    /// is now: the live camera stays, and so does the camera of every key that is in both (same
    /// id). Only a key that comes back (undoing Delete Key, redoing Add Key) or is new brings its own.
    func keepingCameras(of current: SceneDocument) -> SceneDocument {
        var next = self
        next.liveScene.camera = current.liveScene.camera
        next.timeline.keepCameras(from: current.timeline)
        return next
    }
}
