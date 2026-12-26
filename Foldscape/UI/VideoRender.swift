import Foundation
import Observation

/// How the last video render ended, for the strip at the top of the viewport.
enum VideoRenderOutcome: Equatable {
    /// Every frame of the chosen stretch is in the folder.
    case finished(URL, frames: Int)
    /// The movie is saved (and checked); `framesKept` is the frames folder when its frames are
    /// still there: Keep frames was on, or the folder holds more frames than the stretch's.
    case movieSaved(URL, frames: Int, bytes: Int64, framesKept: URL?)
    /// Stopped early; the finished frames stay, and rendering into the folder again resumes.
    case stopped(URL, framesDone: Int, frames: Int)
    /// Failed part-way; the finished frames stay, and rendering into the folder again resumes.
    case failed(String, URL, framesDone: Int, frames: Int)
}

/// Renders a video frame by frame into a `VideoFolder` (step 14). Each frame is an ordinary
/// scene from `Timeline.scene(at:over:)` given to a `FinalRender`: the renderer never sees the
/// timeline, and the window's playback clock plays no part (frame `n` is always at `n ÷ rate`).
///
/// Frames already in the folder are skipped (resume); a frame stopped half-way is started
/// again from nothing next time. Because random numbers come from pixel, sample and frame
/// number only, a resumed video is identical to one rendered in one go (tested).
///
/// For a movie format (step 14b) it then makes the movie from the frames (`MovieWriter`, off
/// the main thread), checks it, puts it in place and, unless Keep frames, removes the frames
/// (not when the folder holds frames outside the stretch: `makeMovie`).
///
/// It lives in the UI layer, beside `AppState`, because it holds the timeline; the GPU work is
/// all `FinalRender`'s.
@Observable
final class VideoRender {
    let folder: VideoFolder
    let frames: VideoFrames
    let width: Int
    let height: Int
    let format: VideoRenderSettings.Format
    /// The movie to make from the frames, and the encoder; nil for a PNG sequence.
    let movie: URL?
    let codec: MovieWriter.Codec?
    let keepFrames: Bool
    /// What the folder records about this video, to recognise it when resuming.
    let record: VideoFolder.Record
    /// The frames this run renders, in order (those not yet in the folder, or all of them).
    let framesToRender: [Int]
    /// False: the frames already in the folder are deleted when `run` starts.
    private let keepFinished: Bool

    /// The render of the frame being drawn now.
    private(set) var current: FinalRender?
    /// Frames this run has rendered; the last few may still be being written.
    private(set) var framesRendered = 0
    /// Frames this run has rendered and written to the folder.
    private(set) var framesDone = 0
    /// True once `stop()` was asked for: it finishes the frame under way, then ends.
    private(set) var isStopping = false
    /// Frames put into the movie so far; nil until the movie is being made.
    private(set) var framesEncoded: Int?
    /// True once the movie is written, checked and in place.
    private(set) var movieSaved = false
    /// True when the movie's frames were left in the folder although Keep frames was off,
    /// because the folder holds frames outside the stretch (`makeMovie`).
    private(set) var framesLeftWithTheRest = false
    @ObservationIgnored private var encodingStarted = Date()
    /// Time the rendered frames took, not counting pauses, for the time-left estimate: their
    /// rendering, plus any wait for a free save (the rest of saving runs alongside the next frame).
    private var finishedSeconds = 0.0
    /// The first save that failed, so the next frame isn't started.
    @ObservationIgnored private var saveFailure: Error?

    @ObservationIgnored private let timeline: Timeline
    /// The live scene: the settings of tracks with no keys.
    @ObservationIgnored private let live: SceneModel

    /// - `keepFinished`: skip frames already in the folder (resume); false deletes them and renders all again.
    /// - `movie`: where to save the movie, for a movie format (the frames go in `folder`).
    init(timeline: Timeline, live: SceneModel = SceneModel(), settings: VideoRenderSettings, pixelSize: SIMD2<Int>,
         folder: URL, movie: URL? = nil, keepFinished: Bool) {
        self.timeline = timeline
        self.live = live
        codec = movie == nil ? nil : MovieWriter.Codec(settings.format)
        self.movie = codec == nil ? nil : movie
        keepFrames = settings.keepFrames
        self.folder = VideoFolder(url: folder)
        frames = settings.frames(length: timeline.length)
        width = pixelSize.x
        height = pixelSize.y
        format = settings.format
        record = VideoFolder.Record(settings: settings, pixelSize: pixelSize)
        self.keepFinished = keepFinished
        let finished = keepFinished ? self.folder.finishedFrames(in: frames.range) : []
        framesToRender = frames.range.filter { !finished.contains($0) }
    }

    /// Frame `n`'s random numbers start at sample `n × 65536`, so no two frames share any
    /// (no frame has more than 65536 samples) and the noise changes every frame. Chosen by
    /// eye on a test clip over noise fixed to the screen (owner, 2026-11-30).
    static func randomOffset(frame: Int) -> Int { frame &* 65_536 }

    /// How many frames may be being written while the next renders. Each save compresses on
    /// one CPU core, so with several at once saving keeps up even where one save takes longer
    /// than a render (a 4K 16-bit draft); each holds its frame's pixels until written (66 MB,
    /// plus a copy while compressing, for a 4K 16-bit frame).
    static let savesAtOnce = 3

    /// Ends after the frame under way.
    func stop() { isStopping = true }

    /// Frames of the video in the folder now: those there before this run plus this run's.
    var framesFinished: Int { frames.count - framesToRender.count + framesDone }

    var isMakingMovie: Bool { framesEncoded != nil }

    /// The frames' progress, then the movie's (a few seconds, its own bar).
    var fractionDone: Double {
        if let framesEncoded { return Double(framesEncoded) / Double(max(frames.count, 1)) }
        guard !framesToRender.isEmpty else { return 1 }
        return (Double(framesRendered) + (current?.fractionDone ?? 0)) / Double(framesToRender.count)
    }

    /// Estimated seconds left, from the frames done (or the current frame's progress at first).
    var secondsLeft: Double? {
        if let framesEncoded {
            guard framesEncoded > 0 else { return nil }
            let elapsed = Date().timeIntervalSince(encodingStarted)
            return elapsed / Double(framesEncoded) * Double(frames.count - framesEncoded)
        }
        let remaining = Double(framesToRender.count - framesRendered)
        if framesRendered > 0 {
            let perFrame = finishedSeconds / Double(framesRendered)
            return max(perFrame * remaining - (current?.renderingSeconds ?? 0), 0)
        }
        guard let current, current.samplesDone > 0 else { return nil }
        let perFrame = current.renderingSeconds / current.fractionDone
        return perFrame * remaining - current.renderingSeconds
    }

    /// Renders the frames, writing each to the folder as it completes. `makeFrame` makes one
    /// frame's render from its scene and random offset (on the window's renderer).
    /// Throws `CancellationError` if the task is cancelled; finished frames stay either way.
    func run(makeFrame: (SceneModel, Int) -> FinalRender, shouldPause: () -> Bool = { false }) async throws {
        try folder.prepare(record: record, timeline: timeline, scene: live,
                           replacing: keepFinished ? 0..<0 : frames.range)
        defer {
            current = nil
        }

        // Frames are written while the next ones render (export timing b): the GPU renders,
        // and up to `savesAtOnce` frames are compressed and written on CPU cores meanwhile.
        // A task group waits for every save before it returns, even when cancelled or failed,
        // so Stop Now keeps each frame that finished rendering, and the movie never starts
        // before the last frame is on disk.
        let folder = folder, frameFormat = format.frameFormat
        try await withThrowingTaskGroup(of: Void.self) { saves in
            var savesRunning = 0
            for frame in framesToRender {
                try Task.checkCancellation()
                // A failed save ends the video before another frame is rendered for nothing.
                if let saveFailure { throw saveFailure }
                if isStopping { break }
                guard !timeline.isEmpty else { break }
                let scene = timeline.scene(at: frames.time(of: frame), over: live)
                let render = makeFrame(scene, Self.randomOffset(frame: frame))
                current = render
                try await render.run(shouldPause: shouldPause)
                // Time spent here, after the GPU's work, is what saving still costs a frame.
                let waitStarted = Date()
                guard let finished = try await render.presentedFrame(as: frameFormat) else { break }
                if savesRunning == Self.savesAtOnce {
                    try await saves.next()
                    savesRunning -= 1
                }
                // Each save counts itself, and notes its error, the moment it ends: `next()`
                // only reaches it once three are queued, which can be minutes later.
                saves.addTask {
                    do {
                        try await finished.write(to: folder.partialURL(frame))
                        try folder.finish(frame)
                    } catch {
                        await self.saveEnded(failure: error)
                        throw error
                    }
                    await self.saveEnded(failure: nil)
                }
                savesRunning += 1
                finishedSeconds += render.renderingSeconds + Date().timeIntervalSince(waitStarted)
                framesRendered += 1
            }
            current = nil
            while try await saves.next() != nil {}
        }
        if movie != nil, !isStopping, folder.finishedFrames(in: frames.range).count == frames.count {
            try await makeMovie()
        }
    }

    /// A frame's save has ended: written, or failed with `failure`.
    private func saveEnded(failure: Error?) {
        if let failure {
            if saveFailure == nil { saveFailure = failure }
        } else {
            framesDone += 1
        }
    }

    /// How the run ended, once `run` has returned or thrown: `error` is what it threw (a
    /// cancellation counts as a stop, so pass nil for it).
    func outcome(error: Error?) -> VideoRenderOutcome {
        let total = frames.count
        if let error {
            return .failed(error.localizedDescription, folder.url,
                           framesDone: folder.finishedFrames(in: frames.range).count, frames: total)
        }
        if let movie, movieSaved {
            let bytes = (try? movie.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
            return .movieSaved(movie, frames: total, bytes: bytes, framesKept: keepFrames || framesLeftWithTheRest ? folder.url : nil)
        }
        let done = folder.finishedFrames(in: frames.range).count
        // Every file being there isn't enough: this run must also have rendered all it set out to.
        if movie == nil, done == total, framesDone == framesToRender.count { return .finished(folder.url, frames: total) }
        return .stopped(folder.url, framesDone: done, frames: total)
    }

    /// Makes the movie from every frame of the stretch (frame `n` at `(n − first) ÷ rate`, so a
    /// stretch's movie starts at 0), checks it reads back whole, then moves it into place. The
    /// frames are removed only after that, so a failure or Stop at any point keeps them all.
    private func makeMovie() async throws {
        guard let movie, let codec else { return }
        framesEncoded = 0
        encodingStarted = Date()
        defer { framesEncoded = nil }
        let partial = folder.partialMovieURL(extension: codec.fileExtension)
        try await MovieWriter.write(frames: frames.range.map(folder.frameURL), to: partial, codec: codec,
                                    width: width, height: height, frameRate: frames.frameRate,
                                    progress: { done in Task { @MainActor in
                                        if let encoded = self.framesEncoded { self.framesEncoded = max(encoded, done) }
                                    } })
        do {
            try Task.checkCancellation()
            try await MovieWriter.check(partial, frames: frames.count, frameRate: frames.frameRate)
            try Task.checkCancellation()
            let fileManager = FileManager.default
            if fileManager.fileExists(atPath: movie.path) {
                _ = try fileManager.replaceItemAt(movie, withItemAt: partial)
            } else {
                try fileManager.moveItem(at: partial, to: movie)
            }
        } catch {
            try? FileManager.default.removeItem(at: partial)
            throw error
        }
        movieSaved = true
        // The movie is safe: a frame that can't be removed just stays. Frames outside the
        // stretch mean the folder is a longer video's kept frames (a full render with Keep
        // frames, then a movie of seconds 2–4 without): removing the stretch's would cut a
        // hole in that set, so they all stay.
        guard !keepFrames, !Task.isCancelled else { return }
        if folder.finishedFrameCount() > frames.count {
            framesLeftWithTheRest = true
        } else {
            try? folder.removeFrames(frames.range)
        }
    }
}
