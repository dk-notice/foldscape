import Foundation

/// The folder a video renders into (step 14): one PNG per frame, `frame_00000.png` on, plus
/// what was rendered, so an interrupted render can carry on later:
/// - `video.foldscape`: the timeline and the live scene, an ordinary scene file (File → Open shows the video's scene);
/// - `video-render.json`: size, frame rate, samples, format and noise (`Record`).
/// A frame is written under a `.partial.png` name and renamed when complete, so a frame file
/// that exists is always whole, even after a crash or Quit mid-frame.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct VideoFolder {
    let url: URL

    static let sceneFileName = "video.foldscape"
    static let recordFileName = "video-render.json"

    /// Everything about the frames apart from the timeline. Two renders with equal records and
    /// equal timelines make identical frames.
    struct Record: Codable, Equatable {
        var width: Int
        var height: Int
        var frameRate: Int
        var samples: Int
        /// The frames' format, `VideoRenderSettings.Format.frameFormat` raw value ("png" or
        /// "png16"): a PNG sequence and a movie made from the same frames share a record.
        var format: String
        /// How the random numbers change from frame to frame (`VideoRender.randomOffset`).
        /// Named so a later change of rule can't be mistaken for the same video.
        var noise = Record.perFrameNoise
        /// Whether adaptive export sampling was enabled (step 62). Missing in older folders → false.
        var adaptiveSampling = false

        static let perFrameNoise = "per-frame-v1"

        init(width: Int, height: Int, frameRate: Int, samples: Int, format: String,
             noise: String = Record.perFrameNoise, adaptiveSampling: Bool = false) {
            self.width = width
            self.height = height
            self.frameRate = frameRate
            self.samples = samples
            self.format = format
            self.noise = noise
            self.adaptiveSampling = adaptiveSampling
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            width = try c.decode(Int.self, forKey: .width)
            height = try c.decode(Int.self, forKey: .height)
            frameRate = try c.decode(Int.self, forKey: .frameRate)
            samples = try c.decode(Int.self, forKey: .samples)
            format = try c.decode(String.self, forKey: .format)
            noise = try c.decodeIfPresent(String.self, forKey: .noise) ?? Record.perFrameNoise
            adaptiveSampling = try c.decodeIfPresent(Bool.self, forKey: .adaptiveSampling) ?? false
        }
    }

    /// What the folder already holds, compared with the video about to render.
    enum Contents: Equatable {
        /// No frames, no record and no `video.foldscape`: nothing to resume or replace.
        case empty
        /// Frames of this same video (same timeline and record): finished frames can be kept.
        case sameVideo
        /// Frames, a record or a `video.foldscape` of a different video (or not of a video at all).
        case otherVideo
    }

    func frameURL(_ frame: Int) -> URL { url.appending(path: Self.frameName(frame) + ".png") }
    func partialURL(_ frame: Int) -> URL { url.appending(path: Self.frameName(frame) + ".partial.png") }
    var sceneURL: URL { url.appending(path: Self.sceneFileName) }
    /// Where a movie is written while it's being made, inside the frames folder; renamed to the
    /// movie's own name once complete and checked, so a movie file that exists is always whole.
    func partialMovieURL(extension ext: String) -> URL { url.appending(path: "movie.partial." + ext) }

    /// The frames folder for a movie: beside it, named after it ("fly-around.mp4" → "fly-around frames").
    static func framesFolder(forMovie movie: URL) -> URL {
        movie.deletingLastPathComponent().appending(path: movie.deletingPathExtension().lastPathComponent + " frames")
    }
    var recordURL: URL { url.appending(path: Self.recordFileName) }

    /// "frame_00012": five digits are 55 minutes at 30 frames a second; longer still sorts
    /// correctly up to a million frames because Finder sorts numbers by value.
    static func frameName(_ frame: Int) -> String {
        "frame_" + String(format: "%05d", frame)
    }

    /// How many finished frames the folder holds, of any number. Names are compared
    /// lowercased, as `contents` does: the usual Mac disk ignores case, so `FRAME_00001.PNG`
    /// is the frame `finishedFrames(in:)` finds.
    func finishedFrameCount() -> Int {
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: url.path)) ?? []).map { $0.lowercased() }
        return names.count { $0.hasPrefix("frame_") && $0.hasSuffix(".png") && !$0.contains(".partial.") }
    }

    /// The finished frames among `frames`.
    func finishedFrames(in frames: Range<Int>) -> Set<Int> {
        Set(frames.filter { FileManager.default.fileExists(atPath: frameURL($0).path) })
    }

    /// `live` is the live scene, which gives the settings of tracks with no keys.
    func contents(comparedWith record: Record, timeline: Timeline, live: SceneModel = SceneModel()) -> Contents {
        let fileManager = FileManager.default
        // Lowercased: the usual Mac disk ignores case, so `Video.foldscape` is the file `prepare`
        // would write over.
        let names = ((try? fileManager.contentsOfDirectory(atPath: url.path)) ?? []).map { $0.lowercased() }
        let hasFrames = names.contains { $0.hasPrefix("frame_") && $0.hasSuffix(".png") }
        let hasRecord = names.contains(Self.recordFileName.lowercased())
        // A `video.foldscape` with no record beside it is never a render's own (`prepare` writes
        // the record first, `removeFrames` removes both): it is a scene someone saved under that
        // name, and `prepare` would overwrite it, so it needs the same answer as stray frames.
        let hasScene = names.contains(Self.sceneFileName.lowercased())
        guard hasFrames || hasRecord || hasScene else { return .empty }
        guard let data = try? Data(contentsOf: recordURL),
              let saved = try? JSONDecoder().decode(Record.self, from: data), saved == record,
              let scene = try? Data(contentsOf: sceneURL),
              let saved = try? SceneFile.contents(from: scene),
              let current = Self.asSaved(timeline, live: live),
              saved.timeline == current.timeline,
              // Only the live settings the timeline shows: none once every track has keys, so
              // folders from before step 37a (which saved the first frame's scene) still match.
              saved.timeline.untracked(saved.scene) == current.timeline.untracked(current.scene)
        else { return .otherVideo }
        return .sameVideo
    }

    /// `timeline` and `live` as reading them back from a file gives them (loading clamps and
    /// fills in defaults), so they compare equal to a saved copy of themselves.
    static func asSaved(_ timeline: Timeline, live: SceneModel = SceneModel()) -> SceneFile.Contents? {
        guard let data = try? SceneFile.data(for: live, timeline: timeline) else { return nil }
        return try? SceneFile.contents(from: data)
    }

    /// Writes the record and the timeline (before the first frame, so a render stopped at any
    /// point can be recognised), and clears frames left half-written by an earlier run.
    /// `replacing`: the frames about to be rendered again, deleted first. A frame counts as finished
    /// because its file is there, so under the new record an old one would pass for the new video's.
    /// Before the record is written: stopped in between, the frames left still match the old one.
    func prepare(record: Record, timeline: Timeline, scene: SceneModel, replacing: Range<Int> = 0..<0) throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        try deleteFrameFiles(replacing)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(record).write(to: recordURL, options: .atomic)
        try SceneFile.data(for: scene, timeline: timeline).write(to: sceneURL, options: .atomic)
        // Only our own half-written files (`partialURL`, `partialMovieURL`): the folder may be
        // one a person keeps other things in, and theirs are never touched.
        for name in (try? fileManager.contentsOfDirectory(atPath: url.path)) ?? []
        where (name.hasPrefix("frame_") && name.hasSuffix(".partial.png")) || name.hasPrefix("movie.partial.") {
            try? fileManager.removeItem(at: url.appending(path: name))
        }
    }

    /// Moves a completed frame from its partial name to its final one, replacing an older frame.
    func finish(_ frame: Int) throws {
        let fileManager = FileManager.default
        let final = frameURL(frame)
        if fileManager.fileExists(atPath: final.path) {
            _ = try fileManager.replaceItemAt(final, withItemAt: partialURL(frame))
        } else {
            try fileManager.moveItem(at: partialURL(frame), to: final)
        }
    }

    /// After a movie is saved (unless Keep frames): removes the frames `frames`, then the record
    /// and timeline once no frame of any number is left, then the folder once it's empty. Only
    /// our own files are ever removed: anything else put in the folder stays, and keeps the
    /// folder. (Finder's `.DS_Store` doesn't count as anything else.)
    func removeFrames(_ frames: Range<Int>) throws {
        let fileManager = FileManager.default
        try deleteFrameFiles(frames)
        func names() throws -> [String] { try fileManager.contentsOfDirectory(atPath: url.path) }
        guard try !names().contains(where: { $0.hasPrefix("frame_") }) else { return }
        for file in [recordURL, sceneURL] where fileManager.fileExists(atPath: file.path) {
            try fileManager.removeItem(at: file)
        }
        let left = try names()
        guard left.allSatisfy({ $0 == ".DS_Store" }) else { return }
        try fileManager.removeItem(at: url)
    }

    private func deleteFrameFiles(_ frames: Range<Int>) throws {
        for frame in finishedFrames(in: frames) {
            try FileManager.default.removeItem(at: frameURL(frame))
        }
    }

    /// Free space on the folder's disk, in bytes (nil if unknown). Asks for an existing parent
    /// when the folder doesn't exist yet.
    func availableBytes() -> Int64? {
        var probe = url
        while !FileManager.default.fileExists(atPath: probe.path), probe.pathComponents.count > 1 {
            probe = probe.deletingLastPathComponent()
        }
        return try? probe.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage
    }
}

nonisolated extension VideoFolder.Record {
    init(settings: VideoRenderSettings, pixelSize: SIMD2<Int>) {
        // Record whether adaptive sampling actually runs (`usesAdaptiveSampling`), so pre-Step-62
        // draft folders (≤ 16 samples, where legacy records decode `false`) still resume cleanly.
        self.init(width: pixelSize.x, height: pixelSize.y, frameRate: settings.frameRate,
                  samples: settings.samples, format: settings.format.frameFormat.rawValue,
                  adaptiveSampling: settings.usesAdaptiveSampling)
    }
}
