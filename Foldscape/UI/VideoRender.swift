import Foundation
import Observation

/// Renders a video frame by frame into a `VideoFolder` (step 14). Each frame is an ordinary
/// scene from `Timeline.scene(at:)` given to a `FinalRender`: the renderer never sees the
/// timeline, and the window's playback clock plays no part (frame `n` is always at `n ÷ rate`).
///
/// Frames already in the folder are skipped (resume); a frame stopped half-way is started
/// again from nothing next time. Because random numbers come from pixel, sample and frame
/// number only, a resumed video is identical to one rendered in one go (tested).
///
/// It lives in the UI layer, beside `AppState`, because it holds the timeline; the GPU work is
/// all `FinalRender`'s.
@Observable
final class VideoRender {
    let folder: VideoFolder
    let frames: VideoFrames
    let width: Int
    let height: Int
    let samples: Int
    let format: VideoRenderSettings.Format
    /// What the folder records about this video, to recognise it when resuming.
    let record: VideoFolder.Record
    /// The frames this run renders, in order (those not yet in the folder, or all of them).
    let framesToRender: [Int]

    /// The frame being rendered now, and its render.
    private(set) var currentFrame: Int?
    private(set) var current: FinalRender?
    /// Frames this run has finished.
    private(set) var framesDone = 0
    /// True once `stop()` was asked for: it finishes the frame under way, then ends.
    private(set) var isStopping = false
    /// Rendering and saving time of the finished frames, not counting pauses, for the
    /// time-left estimate.
    private var finishedSeconds = 0.0

    @ObservationIgnored private let timeline: Timeline

    /// - `keepFinished`: skip frames already in the folder (resume); false re-renders them all.
    init(timeline: Timeline, settings: VideoRenderSettings, pixelSize: SIMD2<Int>, folder: URL, keepFinished: Bool) {
        self.timeline = timeline
        self.folder = VideoFolder(url: folder)
        frames = settings.frames(length: timeline.length)
        width = pixelSize.x
        height = pixelSize.y
        samples = settings.samples
        format = settings.format
        record = VideoFolder.Record(settings: settings, pixelSize: pixelSize)
        let finished = keepFinished ? self.folder.finishedFrames(in: frames.range) : []
        framesToRender = frames.range.filter { !finished.contains($0) }
    }

    /// Frame `n`'s random numbers start at sample `n × 65536`, so no two frames share any
    /// (no frame has more than 65536 samples) and the noise changes every frame. Chosen by
    /// eye on a test clip over noise fixed to the screen (owner, 2026-11-30).
    static func randomOffset(frame: Int) -> Int { frame &* 65_536 }

    /// Ends after the frame under way.
    func stop() { isStopping = true }

    /// Frames of the video in the folder now: those there before this run plus this run's.
    var framesFinished: Int { frames.count - framesToRender.count + framesDone }

    var fractionDone: Double {
        guard !framesToRender.isEmpty else { return 1 }
        return (Double(framesDone) + (current?.fractionDone ?? 0)) / Double(framesToRender.count)
    }

    /// Estimated seconds left, from the frames done (or the current frame's progress at first).
    var secondsLeft: Double? {
        let remaining = Double(framesToRender.count - framesDone)
        if framesDone > 0 {
            let perFrame = finishedSeconds / Double(framesDone)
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
        try folder.prepare(record: record, timeline: timeline, scene: timeline.scene(at: frames.time(of: frames.range.lowerBound)) ?? SceneModel())
        defer {
            current = nil
            currentFrame = nil
        }
        for frame in framesToRender {
            try Task.checkCancellation()
            if isStopping { break }
            guard let scene = timeline.scene(at: frames.time(of: frame)) else { break }
            let render = makeFrame(scene, Self.randomOffset(frame: frame))
            current = render
            currentFrame = frame
            try await render.run(shouldPause: shouldPause)
            let saveStarted = Date()
            try await render.save(as: format.frameFormat, to: folder.partialURL(frame))
            try folder.finish(frame)
            // Writing the PNG counts too: at low samples it can take as long as rendering.
            finishedSeconds += render.renderingSeconds + Date().timeIntervalSince(saveStarted)
            framesDone += 1
        }
    }
}
