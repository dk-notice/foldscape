import Foundation

/// How the last video render ended, for the strip at the top of the viewport.
enum VideoRenderOutcome: Equatable {
    /// Every frame of the chosen stretch is in the folder.
    case finished(URL, frames: Int)
    /// The movie is saved (and checked); `framesKept` is the frames folder when Keep frames was on.
    case movieSaved(URL, frames: Int, bytes: Int64, framesKept: URL?)
    /// Stopped early; the finished frames stay, and rendering into the folder again resumes.
    case stopped(URL, framesDone: Int, frames: Int)
    /// Failed part-way; the finished frames stay, and rendering into the folder again resumes.
    case failed(String, URL, framesDone: Int, frames: Int)
}

/// Running a video render (step 14): the app's side, as `AppState+FinalRender` is for a still.
/// The timeline is copied when it starts, so editing afterwards doesn't touch the video. Like a
/// final render it pauses while the window follows the mouse, keeps the Mac awake, shows
/// progress on the Dock icon and notifies when done.
extension AppState {
    /// The frame size the video settings give for the window as it is now.
    var videoPixelSize: SIMD2<Int> { videoRenderSettings.pixelSize(window: renderProgress.pixelSize) }

    /// The frames the video settings give for the timeline as it is now.
    var videoFrames: VideoFrames { videoRenderSettings.frames(length: timeline.length) }

    /// - `movie`: for a movie format, where to save it (the frames go in `folder`).
    /// - `keepFinished`: skip frames already in the folder (resume); false renders them all again.
    func startVideoRender(in folder: URL, movie: URL? = nil, keepFinished: Bool) {
        pause()  // the render waits while the window previews, and playing previews non-stop
        guard !isRendering, !timeline.isEmpty, let makeFinalRender else { return }
        let size = videoPixelSize, samples = videoRenderSettings.samples
        let video = VideoRender(timeline: timeline, settings: videoRenderSettings, pixelSize: size,
                                folder: folder, movie: movie, keepFinished: keepFinished)
        videoRender = video
        videoRenderOutcome = nil
        Self.askToNotify()
        videoRenderTask = Task {
            let activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled], reason: "Rendering a video")
            defer {
                ProcessInfo.processInfo.endActivity(activity)
                DockProgress.show(nil)
                videoRender = nil
                videoRenderTask = nil
            }
            do {
                try await video.run(makeFrame: { scene, randomOffset in makeFinalRender(scene, size, samples, randomOffset) },
                                    shouldPause: { [renderProgress] in renderProgress.isFollowingTheMouse })
            } catch is CancellationError {
                // Stop Now (or Stop while making the movie): finished frames stay; reported below like a stop.
            } catch {
                let done = video.folder.finishedFrames(in: video.frames.range).count
                videoRenderOutcome = .failed(error.localizedDescription, folder, framesDone: done, frames: video.frames.count)
                Self.notify("Video render failed", error.localizedDescription)
                return
            }
            let total = video.frames.count
            let done = video.folder.finishedFrames(in: video.frames.range).count
            if let movie = video.movie, video.movieSaved {
                let bytes = (try? movie.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                videoRenderOutcome = .movieSaved(movie, frames: total, bytes: bytes, framesKept: video.keepFrames ? folder : nil)
                Self.notify("Movie saved", "“\(movie.lastPathComponent)”, \(total) frames")
            } else if done == total && video.movie == nil {
                videoRenderOutcome = .finished(folder, frames: total)
                Self.notify("Video rendered", "\(total) frames in “\(folder.lastPathComponent)”")
            } else {
                videoRenderOutcome = .stopped(folder, framesDone: done, frames: total)
            }
        }
    }

    /// Finishes the frame under way, then stops.
    func stopVideoRender() { videoRender?.stop() }

    /// Stops at once; the frame under way is dropped, finished frames stay.
    func stopVideoRenderNow() { videoRenderTask?.cancel() }

    /// Estimated seconds to render `pixels` at `samples`, from the window's measured time per
    /// sample; nil until the window has measured one.
    func estimatedRenderSeconds(pixels: SIMD2<Int>, samples: Int) -> Double? {
        guard let milliseconds = renderProgress.millisecondsPerRefineSample else { return nil }
        let window = renderProgress.pixelSize
        return milliseconds / 1000 * Double(pixels.x * pixels.y) / Double(max(window.x * window.y, 1)) * Double(samples)
    }
}
