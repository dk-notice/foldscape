import Foundation

/// A video about to render, set against where it is going (step 65g): what the frames folder
/// already holds, whether a movie is already at the path, and the disk space. The Render Video
/// dialog turns each finding into a question; the control channel's `video start` takes the
/// answers on its command line and is refused where one is missing (`decision`). Both read the
/// same findings, so a command can't start a render the dialog would have asked about.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct VideoRenderPlan {
    let settings: VideoRenderSettings
    let pixelSize: SIMD2<Int>
    let frames: VideoFrames
    /// The frames folder: the destination itself for a PNG sequence, beside the movie otherwise.
    let folder: VideoFolder
    /// Where the movie is saved; nil for a PNG sequence.
    let movie: URL?
    let contents: VideoFolder.Contents
    /// The stretch's frames already in the folder, whichever video they belong to.
    let framesDone: Int
    /// Finished frames in the folder that are not of the stretch.
    let framesOutsideStretch: Int
    let movieExists: Bool
    /// False when `from` or `to` leaves part of the clip out.
    let isWholeClip: Bool
    /// Free space on the folder's disk; nil if unknown, which never counts as too little.
    var freeBytes: Int64?

    init(settings: VideoRenderSettings, pixelSize: SIMD2<Int>, timeline: Timeline, live: SceneModel,
         folder: URL, movie: URL?) {
        self.settings = settings
        self.pixelSize = pixelSize
        frames = settings.frames(length: timeline.length)
        self.folder = VideoFolder(url: folder)
        self.movie = movie
        contents = self.folder.contents(comparedWith: VideoFolder.Record(settings: settings, pixelSize: pixelSize),
                                        timeline: timeline, live: live)
        framesDone = self.folder.finishedFrames(in: frames.range).count
        // Never below 0: the two are counted in different ways (a listing, and asking for each
        // frame by name), which a disk that tells capitals apart could answer differently.
        framesOutsideStretch = max(0, self.folder.finishedFrameCount() - framesDone)
        movieExists = movie.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        var whole = settings
        whole.start = 0
        whole.end = nil
        isWholeClip = frames.range == whole.frames(length: timeline.length).range
        freeBytes = self.folder.availableBytes()
    }

    /// A movie is already at the path and the folder holds frames of this same video outside
    /// the stretch: that movie is most likely of more than the stretch, and this render would
    /// put the stretch's shorter movie in its place. (The record doesn't hold the stretch a
    /// folder's frames were rendered for, so the frames themselves are the sign.)
    var replacesALongerMovie: Bool {
        movieExists && contents == .sameVideo && framesOutsideStretch > 0
    }

    /// "frames 8–15 (2 s)", for the texts that say what the stretch's movie would hold.
    var stretchText: String {
        // The same on every Mac (a script reads it): a point, never a comma.
        let seconds = (Double(frames.count) / Double(frames.frameRate))
            .formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")))
        return "frames \(frameNumbers) (\(seconds) s)"
    }

    /// "8–15": the stretch's first and last frame.
    private var frameNumbers: String { "\(frames.range.lowerBound)–\(frames.range.upperBound - 1)" }
    /// The movie's path in a text; only asked where there is a movie.
    private var moviePath: String { movie?.path ?? "" }
    /// The frames folder's name in a text, in quotes.
    private var place: String { "“\(folder.url.lastPathComponent)”" }

    /// " with one of frames 8–15 (2 s) only" when the stretch is part of the clip, for the
    /// texts about a movie already at the path whose frames are gone: what it held isn't
    /// known, so they say what the new one will.
    private var withTheStretchOnly: String {
        isWholeClip ? "" : " with one of \(stretchText) only"
    }

    /// The frames left to render when the finished ones are kept, or all of them.
    func framesToRender(keepFinished: Bool) -> Int {
        keepFinished ? frames.count - framesDone : frames.count
    }

    /// The most disk the render may take: the frames still to render, plus the movie.
    func neededBytes(keepFinished: Bool) -> Int64 {
        settings.frameBytesOnDisk(pixelSize: pixelSize, frames: framesToRender(keepFinished: keepFinished))
            + (movie == nil ? 0 : settings.movieBytes(pixelSize: pixelSize, frames: frames.count))
    }

    func isLowOnDisk(keepFinished: Bool) -> Bool {
        guard let freeBytes else { return false }
        return neededBytes(keepFinished: keepFinished) > freeBytes
    }

    /// What a script should know that the dialog's Replace question tells a person: replacing
    /// part of another video leaves the rest of it in the folder, and under the new record
    /// those frames pass for this video's, so a later resume of a longer stretch would keep
    /// them.
    var notes: [String] {
        if replacesALongerMovie {
            return ["the movie at \(moviePath) is replaced by one of \(stretchText) only; the "
                        + "\(framesOutsideStretch) other frames of this video stay in \(place), "
                        + "and so do the stretch's, whatever keep-frames says"]
        }
        if contents == .empty, movieExists, !isWholeClip {
            return ["the movie at \(moviePath) is replaced by one of \(stretchText) only"]
        }
        guard contents == .otherVideo, framesOutsideStretch > 0 else { return [] }
        return ["\(framesOutsideStretch) frames of another video outside frames \(frameNumbers) "
                    + "stay in \(place) and count as this "
                    + "video's once it starts: a later resume keeps them, and a movie's frames stay with them "
                    + "whatever keep-frames says. Use an empty folder for a whole new video"]
    }

    // MARK: Answers given ahead (the control channel)

    /// What to do with frames or a movie already at the destination.
    enum OnExisting: String, CaseIterable, Sendable {
        /// Keep this same video's finished frames and render the rest.
        case resume
        /// Delete this same video's frames and render them all again.
        case restart
        /// Delete the stretch's frames whichever video they belong to, and render anew.
        case replace
    }

    /// Why a render can't start as asked; the text names the option that would let it.
    struct Refusal: Error, Equatable, CustomStringConvertible {
        let description: String
    }

    /// Whether the render may start with these answers: `keepFinished` as `VideoRender` takes
    /// it, or the refusal. Nothing at the destination needs no answer, and an answer given
    /// anyway is fine, so a script can send the same line twice.
    func decision(onExisting: OnExisting?, allowsLowDisk: Bool) -> Result<Bool, Refusal> {
        let total = frames.count
        let keepFinished: Bool
        switch (contents, onExisting) {
        case (.empty, .resume) where movieExists:
            // Its frames were removed when it was saved: there is nothing left to carry on from.
            return .failure(Refusal(description: "the movie is already at \(moviePath) and no frames are left to "
                                        + "resume from: on-existing=restart renders it again and replaces it"
                                        + withTheStretchOnly))
        case (.empty, nil) where movieExists:
            return .failure(Refusal(description: "a movie is already at \(moviePath): "
                                        + "on-existing=restart renders it again and replaces it" + withTheStretchOnly))
        case (.empty, _):
            keepFinished = false
        case (.sameVideo, nil) where replacesALongerMovie, (.sameVideo, .resume) where replacesALongerMovie:
            // Resume is no answer to this: it says "carry on", not "replace my movie with a
            // shorter one". Only the answer that already replaces a saved movie lets it through.
            return .failure(Refusal(description: "a movie is already at \(moviePath) and \(place) holds "
                                        + "\(framesOutsideStretch) frames of this video outside the stretch, so that movie is "
                                        + "most likely longer: this render would replace it with one of \(stretchText) only. "
                                        + "Give the stretch a movie path of its own, or on-existing=restart renders the "
                                        + "stretch again and replaces the movie"))
        case (.sameVideo, nil):
            return .failure(Refusal(description: "\(framesDone) of \(total) frames of this video are already in \(place): "
                                        + "on-existing=resume renders only the missing ones, on-existing=restart all again"))
        case (.sameVideo, .resume):
            keepFinished = true
        case (.sameVideo, _):
            keepFinished = false
        case (.otherVideo, .replace):
            keepFinished = false
        case (.otherVideo, _):
            return .failure(Refusal(description: "\(place) holds a different video (another timeline, size, "
                                        + "frame rate, samples or format): on-existing=replace deletes any frames "
                                        + "\(frameNumbers), replaces its "
                                        + "\(VideoFolder.sceneFileName) and renders the frames anew"))
        }
        if isLowOnDisk(keepFinished: keepFinished), !allowsLowDisk, let freeBytes {
            return .failure(Refusal(description: "the disk may run out of space: the render could take up to "
                                        + "\(neededBytes(keepFinished: keepFinished).formatted(.byteCount(style: .file))) and "
                                        + "\(freeBytes.formatted(.byteCount(style: .file))) is free: "
                                        + "low-disk=allow renders anyway"))
        }
        return .success(keepFinished)
    }

    // MARK: A path given by name

    /// The frames folder and movie for a destination path: a folder for a PNG sequence, a movie
    /// file (`.mp4`, or `.mov` for ProRes) otherwise, its frames in a folder beside it. Checked
    /// before anything renders, as the file panels check a chosen place: the path must suit the
    /// format, and its parent folder must exist.
    static func destination(path: String, format: VideoRenderSettings.Format) throws -> (folder: URL, movie: URL?) {
        let url = URL(fileURLWithPath: path).standardizedFileURL
        let fileManager = FileManager.default
        func isFolder(_ url: URL) -> Bool? {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return nil }
            return isDirectory.boolValue
        }
        let parent = url.deletingLastPathComponent()
        guard isFolder(parent) == true else {
            throw Refusal(description: "destination folder does not exist: \(parent.path)")
        }
        let ending = url.pathExtension.lowercased()
        guard format.isMovie else {
            // A movie's name with a sequence's format is most likely a forgotten `format=`.
            guard ending != "mp4", ending != "mov" else {
                throw Refusal(description: "a \(format.name) goes in a folder, not a .\(ending) file: for a movie give "
                                + "format=h264, format=hevc10 (.mp4) or format=prores (.mov)")
            }
            guard isFolder(url) != false else {
                throw Refusal(description: "a \(format.name) goes in a folder, and a file is at \(url.path)")
            }
            return (url, nil)
        }
        guard !path.hasSuffix("/"), isFolder(url) != true else {
            throw Refusal(description: "a \(format.name) is saved as a .\(format.movieExtension) file, and \(url.path) is a folder")
        }
        guard ending == format.movieExtension else {
            throw Refusal(description: "a \(format.name) is saved as a .\(format.movieExtension) file: \(url.path)")
        }
        let folder = VideoFolder.framesFolder(forMovie: url)
        guard isFolder(folder) != false else {
            throw Refusal(description: "the movie's frames go in a folder beside it, and a file is at \(folder.path)")
        }
        return (folder, url)
    }
}

nonisolated extension VideoRenderSettings {
    /// The most disk `frames` frames may take (`Format.bytesPerPixelOnDisk`).
    func frameBytesOnDisk(pixelSize: SIMD2<Int>, frames: Int) -> Int64 {
        Int64(frames) * Int64(pixelSize.x * pixelSize.y * format.bytesPerPixelOnDisk)
    }

    /// About what the movie of `frames` frames takes; 0 for a PNG sequence.
    func movieBytes(pixelSize: SIMD2<Int>, frames: Int) -> Int64 {
        Int64(Double(frames * pixelSize.x * pixelSize.y) * format.movieBytesPerPixel(samples: samples))
    }

    /// The format's size limit when a frame of `pixelSize` is bigger than its encoder takes, else nil.
    func movieSideLimit(exceededBy pixelSize: SIMD2<Int>) -> Int? {
        guard let maxSide = format.movieMaxSide else { return nil }
        return max(pixelSize.x, pixelSize.y) > maxSide ? maxSide : nil
    }
}
