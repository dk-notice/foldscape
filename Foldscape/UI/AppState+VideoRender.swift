import Foundation

/// Running a video render (step 14): the app's side, as `AppState+FinalRender` is for a still.
/// The timeline is copied when it starts, so editing afterwards doesn't touch the video. Like a
/// final render it pauses while the window follows the mouse, keeps the Mac awake, shows
/// progress on the Dock icon and notifies when done.
extension AppState {
    /// The frame size the video settings give for the window as it is now.
    var videoPixelSize: SIMD2<Int> { videoRenderSettings.pixelSize(window: viewport.renderProgress.pixelSize) }

    /// The frames the video settings give for the timeline as it is now.
    var videoFrames: VideoFrames { videoRenderSettings.frames(length: timeline.length) }

    /// The trial render's seconds per pixel per sample for these frames of the timeline as it
    /// is now (`ExportTrial`), for a time estimate; nil if it gave none.
    func videoTrialCost(frames: [Int], frameRate: Int, aspect: Double) async -> Double? {
        let document = document
        let scenes = document.timeline.isEmpty ? [] : frames.map { frame in
            (document.playingScene(at: Double(frame) / Double(frameRate)), randomOffset: VideoRender.randomOffset(frame: frame))
        }
        return await measureExportCost?(scenes, aspect)
    }

    /// - `movie`: for a movie format, where to save it (the frames go in `folder`).
    /// - `keepFinished`: skip frames already in the folder (resume); false deletes them and renders all again.
    /// - `settings`: nil for the dialog's. The control channel gives its own and leaves the dialog's alone.
    /// - `announces`: false for a video started over the control channel, which reads the end
    ///   with `video status` instead: no notification, and no banner left in later screenshots
    ///   (as its `render` leaves none).
    func startVideoRender(in folder: URL, movie: URL?, keepFinished: Bool,
                          settings: VideoRenderSettings? = nil, announces: Bool = true) {
        pause()  // the render waits while the window previews, and playing previews non-stop
        guard !isRendering, !timeline.isEmpty, let makeFinalRender else { return }
        let settings = settings ?? videoRenderSettings
        let size = settings.pixelSize(window: viewport.renderProgress.pixelSize), samples = settings.samples
        let adaptive = settings.adaptiveSampling
        let video = VideoRender(timeline: timeline, live: liveScene, settings: settings, pixelSize: size,
                                folder: folder, movie: movie, keepFinished: keepFinished)
        videoRender = video
        videoRenderOutcome = nil
        lastVideoRun = nil
        if announces { Self.askToNotify() }
        videoRenderTask = Task {
            let activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled], reason: "Rendering a video")
            defer {
                ProcessInfo.processInfo.endActivity(activity)
                DockProgress.show(nil)
                videoRender = nil
                videoRenderTask = nil
            }
            var failure: Error?
            do {
                try await video.run(makeFrame: { scene, randomOffset in
                    makeFinalRender(scene, size, samples, randomOffset, adaptive)
                }, shouldPause: { [renderProgress = viewport.renderProgress] in renderProgress.isFollowingTheMouse })
            } catch is CancellationError {
                // Stop Now (or Stop while making the movie): finished frames stay; reported like a stop.
            } catch {
                failure = error
            }
            let outcome = video.outcome(error: failure)
            lastVideoRun = (video, outcome)
            guard announces else { return }
            videoRenderOutcome = outcome
            switch outcome {
            case .failed(let message, _, _, _):
                Self.notify("Video render failed", message)
            case .movieSaved(let movie, let frames, _, _):
                Self.notify("Movie saved", "“\(movie.lastPathComponent)”, \(frames) frames")
            case .finished(let url, let frames):
                Self.notify("Video rendered", "\(frames) frames in “\(url.lastPathComponent)”")
            case .stopped:
                break  // the user stopped it: nothing to tell them
            }
        }
    }

    /// Finishes the frame under way, then stops.
    func stopVideoRender() { videoRender?.stop() }

    /// Stops at once; the frame under way is dropped, finished frames stay.
    func stopVideoRenderNow() { videoRenderTask?.cancel() }
}
