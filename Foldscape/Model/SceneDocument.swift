import Foundation

/// Everything a scene file holds: the scene, the mixer and the timeline, with the rules for where
/// an edit goes and what undo puts back. `AppState` keeps the cursor, playback and the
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
    var cameraSlots = CameraSlots()

    // MARK: The scene at the cursor

    /// The moment at `time`, if any: where an edit changes keys instead of adding them.
    func keyIndex(at time: Double) -> Int? { timeline.momentIndex(at: time) }

    /// There are keys, and none at `time`: the picture is their blend, and an edit to a track
    /// with keys adds one there.
    func isBetweenKeys(at time: Double) -> Bool { !timeline.isEmpty && keyIndex(at: time) == nil }

    /// Add Key (for `names`, every track unless given) has something to do at `time`: no moment
    /// there, or one where one of those tracks has no key (an edit there keyed only some tracks).
    func canAddKey(at time: Double, in names: [Track.Name] = Track.Name.allCases) -> Bool {
        canAddKey(atMoment: timeline.moment(at: time)?.time, in: names)
    }

    /// The same, for a caller that has already found the moment at the time, if there is one
    /// (the strip, which asks per row at every redraw and holds the list of moments).
    func canAddKey(atMoment moment: Double?, in names: [Track.Name]) -> Bool {
        guard let moment else { return true }
        return names.contains { timeline.track($0).keyIndex(at: moment) == nil }
    }

    /// The scene an edit at `time` starts from, and the paused picture: the live scene without
    /// keys, otherwise each track's settings over the live scene. Within half a gap of a moment
    /// it is that moment's keys, each exactly: the cursor counts as on them (`keyIndex(at:)`),
    /// and an edit changes them (`Timeline.addKey` snaps to the moment, then finds each track's
    /// key from there), so it must start from them, not from the blend a hair away (whose other
    /// values it would write in).
    func scene(at time: Double) -> SceneModel {
        guard !timeline.isEmpty else { return liveScene }
        return timeline.scene(at: snapped(time), over: liveScene, snapsToKeys: true)
    }

    /// The picture at exactly `time`, with no snapping to a key: what playback and the video
    /// dialog's trial render show, so they match the video (`VideoRender` reads `Timeline.scene(at:over:)`).
    func playingScene(at time: Double) -> SceneModel {
        timeline.isEmpty ? liveScene : timeline.scene(at: time, over: liveScene)
    }

    /// `time`, or the time of the moment the cursor counts as being on there.
    private func snapped(_ time: Double) -> Double {
        timeline.moment(at: time)?.time ?? time
    }

    // MARK: Edits

    /// Tracks that differ between `scene(at: time)` and `edited` and already have keys elsewhere
    /// (not at `time`): editing them inserts a key when Auto-Key is on, or stays a transient
    /// preview when Auto-Key is off.
    func tracksThatWouldAutoKey(_ edited: SceneModel, at time: Double) -> [Track.Name] {
        let current = scene(at: time)
        let snapped = snapped(time)
        return Track.Name.allCases.filter { name in
            let track = timeline.track(name)
            guard !track.keys.isEmpty, track.keyIndex(at: snapped) == nil else { return false }
            return name.settings.contains { !$0.isEqual(current, edited) }
        }
    }

    /// This document with `edited` as the scene at `time`. Only the tracks whose settings the
    /// edit changed take it: a track with a key there changes that key, a track with keys
    /// elsewhere gets a new key there when `autoKey` is on (or is left untouched when `autoKey` is
    /// off), and a track with no keys changes the live scene. Orbiting between keys adds a Camera
    /// key and nothing else when `autoKey` is on.
    func editing(_ edited: SceneModel, at time: Double, autoKey: Bool) -> SceneDocument {
        var next = self
        let current = scene(at: time)
        let snapped = snapped(time)
        let changed = Track.Name.allCases.filter { name in name.settings.contains { !$0.isEqual(current, edited) } }
        let keyed = changed.filter { !timeline.track($0).keys.isEmpty }
        for name in changed where !keyed.contains(name) { name.copy(from: edited, into: &next.liveScene) }
        let keyedToWrite = autoKey ? keyed : keyed.filter { timeline.track($0).keyIndex(at: snapped) != nil }
        if !keyedToWrite.isEmpty { next.timeline.addKey(edited, at: time, in: keyedToWrite) }
        return next
    }

    /// Whether `next` (this document after an edit) has a key this one hasn't: such an edit is an
    /// undo step even when it only moved the camera.
    func addsKey(_ next: SceneDocument) -> Bool { next.timeline.keyCount > timeline.keyCount }

    /// Adds a key in each of `names` (every track unless given; a lane's + gives its tracks) at
    /// `time` holding `scene` (the scene there, camera included). Returns the key's time: right
    /// beside a neighbour it lands a little further on, or on the neighbour where there is no
    /// room. On a key it replaces its settings.
    @discardableResult
    mutating func addKey(_ scene: SceneModel, at time: Double, in names: [Track.Name] = Track.Name.allCases) -> Double {
        timeline.addKey(scene, at: time, in: names)
    }

    /// Removes the keys of `names` (every track unless given) at their moment `index`. A track
    /// left with no keys hands its settings as they were there to the live scene, so the picture
    /// stays where it was; deleting the last key makes the whole scene, camera included, the live
    /// scene.
    mutating func deleteKey(at index: Int, in names: [Track.Name] = Track.Name.allCases) {
        let before = scene(at: timeline.moments(in: names)[index].time)
        let hadKeys = Track.Name.allCases.filter { !timeline.track($0).keys.isEmpty }
        timeline.removeMoment(at: index, in: names)
        for name in hadKeys where timeline.track(name).keys.isEmpty {
            name.copy(from: before, into: &liveScene)
        }
    }

    /// Removes every key of `names` (a lane's tracks), leaving their settings as they are at
    /// `time` in the live scene, so the picture there doesn't jump (FilmCraft does the
    /// same).
    mutating func clearTracks(_ names: [Track.Name], at time: Double) {
        let before = scene(at: time)
        for name in names {
            name.copy(from: before, into: &liveScene)
            timeline.removeKeys(of: name)
        }
    }

    // MARK: Undo

    /// What undo records and compares: everything but the live scene's camera, which is put
    /// aside as the default one, so two states that differ only in the view are equal. A part
    /// added to `SceneModel` is undone without being named here.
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
