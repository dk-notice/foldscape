import Foundation

/// Everything a scene file holds: the scene, the mixer and the timeline, with the rules for where
/// an edit goes and what undo puts back (step 35). `AppState` keeps the cursor, playback and the
/// undo manager; it asks this type what each edit does, so the rules can be tested without them.
///
/// With an empty timeline the picture is `liveScene`. With keys, each track with keys holds its
/// own settings and `liveScene` gives the rest (its camera is still the window's view while the
/// Camera track has no keys).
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

    /// The moment at `time`, if any: where an edit changes keys instead of adding them.
    func keyIndex(at time: Double) -> Int? { timeline.momentIndex(at: time) }

    /// There are keys, and none at `time`: the picture is their blend, and an edit adds a key.
    func isBetweenKeys(at time: Double) -> Bool { !timeline.isEmpty && keyIndex(at: time) == nil }

    /// The scene an edit at `time` starts from: the live scene without keys, otherwise each
    /// track's settings at `time` over the live scene (on a key, that key's).
    func scene(at time: Double) -> SceneModel {
        timeline.isEmpty ? liveScene : timeline.scene(at: time, over: liveScene)
    }

    // MARK: Edits

    /// This document with `edited` as the scene at `time`: written into the live scene (no keys);
    /// on a moment into each track's key there, a track without one getting one only if the edit
    /// changed its settings; between keys as a new key in every track.
    func editing(_ edited: SceneModel, at time: Double) -> SceneDocument {
        var next = self
        if timeline.isEmpty {
            next.liveScene = edited
        } else if let m = keyIndex(at: time) {
            let current = scene(at: time)
            let changed = Track.Name.allCases.filter { name in name.settings.contains { !$0.isEqual(current, edited) } }
            next.timeline.setScene(edited, ofMomentAt: m, adding: changed)
        } else {
            next.timeline.addKey(edited, at: time)
        }
        return next
    }

    /// Adds a key in every track at `time` holding `scene` (the scene there, camera included).
    /// Returns the key's time: right beside a neighbour it lands a little further on. On a key it
    /// replaces its settings.
    @discardableResult
    mutating func addKey(_ scene: SceneModel, at time: Double) -> Double {
        timeline.addKey(scene, at: time)
    }

    /// Removes every track's key at moment `index`. A track left with no keys hands its settings
    /// as they were there to the live scene, so the picture stays where it was; deleting the last
    /// key makes the whole scene, camera included, the live scene.
    mutating func deleteKey(at index: Int) {
        let before = scene(at: timeline.moments[index].time)
        let hadKeys = Track.Name.allCases.filter { !timeline.track($0).keys.isEmpty }
        timeline.removeMoment(at: index)
        for name in hadKeys where timeline.track(name).keys.isEmpty {
            name.copy(from: before, into: &liveScene)
        }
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
