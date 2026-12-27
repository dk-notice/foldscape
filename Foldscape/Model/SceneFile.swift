import Foundation

/// A scene saved as JSON: the format name, a version number, the scene and, if in use, the
/// mixer (step 12a) and the timeline (step 12d). Example:
///
///     { "format": "foldscape-scene", "version": 2,
///       "scene": { "camera": { … }, "fractal": { … } },
///       "mixer": { "amount": 0.4, "b": { … } },
///       "timeline": { "length": 10, "tracks": { "camera": [ … ], "surface": [ … ] } } }
///
/// (The timeline's own format: `Timeline`'s "Saving and loading".)
///
/// The mixer and timeline sit beside the scene, not inside it, so `SceneModel` stays one picture:
/// what the renderer draws, what presets and rendered images store. A file without them (every
/// file from before step 12, every preset) opens with them empty; an older Foldscape ignores them
/// and opens the scene.
///
/// The version only goes up for a change old code can't read safely. Version 2 (step 37a) stores
/// the timeline as tracks, which version 1 readers would drop without a word; only a file with
/// keys says 2, so presets, rendered images and files without keys still open in older
/// Foldscapes. Adding a field doesn't need a new version: a field missing from an older file keeps its default (each model struct's
/// `init(from:)`). Everything read is clamped (`SceneModel.clamped()`), so a hand-edited or
/// damaged file can't crash the renderer.
nonisolated enum SceneFile {
    static let format = "foldscape-scene"
    static let currentVersion = 2
    /// What a file without timeline keys says: older Foldscapes read it fully.
    static let versionWithoutKeys = 1

    enum ReadError: LocalizedError, Equatable {
        case notAScene
        case newerVersion(Int)

        var errorDescription: String? {
            switch self {
            case .notAScene: "This isn't a Foldscape scene file."
            case .newerVersion(let version):
                "This scene was saved by a newer Foldscape (file version \(version)); this one reads up to version \(SceneFile.currentVersion)."
            }
        }
    }

    /// What a file holds.
    struct Contents: Equatable {
        var scene: SceneModel
        var mixer = Mixer()
        var timeline = Timeline()
        var cameraSlots = CameraSlots()
        /// What was in the file but damaged, so it isn't here. Saving these contents over the
        /// file would lose it for good (`AppState+Files` asks where instead).
        var leftOut = LeftOut()
    }

    /// The parts of a file that couldn't be read and were left out, rather than refusing the
    /// whole file. Only the timeline, mixer and camera slots can be: a damaged scene refuses the file.
    struct LeftOut: Equatable {
        /// Keys skipped one by one, damaged or with no room before the longest length
        /// (`Timeline.clamped()`); the rest of the timeline loaded.
        var timelineKeys = 0
        /// The timeline as a whole wouldn't read.
        var timeline = false
        /// The mixer wouldn't read. It is one piece: end B is one picture, and half of one is a
        /// different picture.
        var mixer = false
        /// The saved camera slots wouldn't read.
        var cameraSlots = false

        var isEmpty: Bool { self == LeftOut() }

        /// For the alert: "2 timeline keys and the mixer were damaged and left out."
        var sentence: String {
            var parts: [String] = []
            if timeline { parts.append("The timeline") }
            if timelineKeys == 1 { parts.append("1 timeline key") }
            if timelineKeys > 1 { parts.append("\(timelineKeys) timeline keys") }
            if mixer { parts.append(parts.isEmpty ? "The mixer" : "the mixer") }
            if cameraSlots { parts.append(parts.isEmpty ? "The camera slots" : "the camera slots") }
            let isOne = parts.count == 1 && timelineKeys <= 1 && !cameraSlots
            return parts.joined(separator: " and ") + (isOne ? " was" : " were") + " damaged and left out."
        }
    }

    /// An empty mixer, timeline or camera slots aren't written, so single scenes (presets,
    /// rendered images) read as before.
    static func data(for scene: SceneModel, mixer: Mixer = Mixer(), timeline: Timeline = Timeline(),
                     cameraSlots: CameraSlots = CameraSlots()) throws -> Data {
        let encoder = JSONEncoder()
        // Readable and stable, so files diff cleanly and are pleasant to edit by hand.
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(Envelope(format: format, version: timeline.isEmpty ? versionWithoutKeys : currentVersion,
                                           scene: scene,
                                           mixer: mixer == Mixer() ? nil : mixer,
                                           timeline: timeline == Timeline() ? nil : timeline,
                                           cameraSlots: cameraSlots.isEmpty ? nil : cameraSlots))
    }

    static func data(for contents: Contents) throws -> Data {
        try data(for: contents.scene, mixer: contents.mixer, timeline: contents.timeline,
                 cameraSlots: contents.cameraSlots)
    }

    static func scene(from data: Data) throws -> SceneModel {
        try contents(from: data).scene
    }

    static func contents(from data: Data) throws -> Contents {
        let decoder = JSONDecoder()
        // Read the header on its own first, so a newer file gets the right message even if
        // its scene section no longer decodes.
        guard let header = try? decoder.decode(Header.self, from: data), header.format == format else {
            throw ReadError.notAScene
        }
        guard header.version <= currentVersion else { throw ReadError.newerVersion(header.version) }
        // Header is valid, so a decode failure now means the scene data itself is corrupted:
        // preserve `DecodingError` rather than misreporting the file as not a Foldscape scene.
        var envelope = try decoder.decode(Envelope.self, from: data)
        // A file from before the Material Mask opens with its drivers as masks, each material
        // converted by itself (`Material.replaceSharedDriversWithMask()`). Where the results
        // wouldn't blend into each other smoothly, the whole file is read again with its
        // drivers kept. A file saved since reads the same both times: it holds its masks.
        if !Material.blendWithoutAStep(envelope.materials) {
            decoder.userInfo[Material.keepsDriversAsSaved] = true
            envelope = try decoder.decode(Envelope.self, from: data)
        }
        let timeline = envelope.timeline?.clamped() ?? Timeline()
        // Keys clamping found no room for (crammed past the longest length) are lost like damaged ones.
        var leftOut = envelope.leftOut
        leftOut.timelineKeys += (envelope.timeline?.keyCount ?? 0) - timeline.keyCount
        return Contents(scene: envelope.scene.clamped(), mixer: envelope.mixer?.clamped() ?? Mixer(),
                        timeline: timeline,
                        cameraSlots: envelope.cameraSlots?.clamped() ?? CameraSlots(),
                        leftOut: leftOut)
    }

    private struct Header: Decodable {
        var format: String
        var version: Int
    }

    fileprivate struct Envelope: Codable {
        var format: String
        var version: Int
        var scene: SceneModel
        var mixer: Mixer?
        var timeline: Timeline?
        var cameraSlots: CameraSlots?
        /// Filled in by reading; never written.
        var leftOut = LeftOut()

        private enum CodingKeys: String, CodingKey { case format, version, scene, mixer, timeline, cameraSlots }

        /// Every material the file holds: the scene's, Mixer B's and each timeline key's (a
        /// key of another track than Surface holds the default material).
        var materials: [Material] {
            [scene.material] + (mixer?.b.map { [$0.material] } ?? [])
                + (timeline?.tracks.flatMap { $0.keys.map(\.scene.material) } ?? [])
        }
    }
}

nonisolated fileprivate extension SceneFile.Envelope {
    /// A damaged mixer, timeline (or timeline key), or camera slots is left out rather than losing
    /// the scene with it, and noted in `leftOut`.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.decode(String.self, forKey: .format)
        version = try c.decode(Int.self, forKey: .version)
        scene = try c.decode(SceneModel.self, forKey: .scene)
        do {
            mixer = try c.decodeIfPresent(Mixer.self, forKey: .mixer)
        } catch {
            leftOut.mixer = true
        }
        do {
            let reading = try c.decodeIfPresent(Timeline.Reading.self, forKey: .timeline)
            timeline = reading?.timeline
            leftOut.timelineKeys = reading?.damagedKeys ?? 0
        } catch {
            leftOut.timeline = true
        }
        do {
            cameraSlots = try c.decodeIfPresent(CameraSlots.self, forKey: .cameraSlots)
        } catch {
            leftOut.cameraSlots = true
        }
    }
}
