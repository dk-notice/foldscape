import Foundation
import ImageIO

/// The control channel's `video` commands (step 65g): render the timeline to a folder or movie
/// path given by name, with no file panel and no questions. What the Render Video dialog asks
/// about (frames already there, another video's frames, too little disk) is found by the same
/// `VideoRenderPlan`, answered here by the request's `on-existing=` and `low-disk=`, and refused
/// where the answer is missing. The render itself is the dialog's (`startVideoRender`).
extension AppState {
    func performVideoControl(_ command: ControlCommand.VideoCommand) async throws -> String {
        switch command {
        case .check(let request):
            let check = try videoCheck(request)
            var reply = check.reply
            if request.wantsEstimate {
                // The trial is a render of its own: never beside another, as the dialog, which
                // can't be opened during a render, never times one then.
                reply["estimate"] = isRendering
                    ? ["seconds": NSNull(), "note": "not measured while a render is running"] as [String: Any]
                    : await videoEstimate(check.plan)
            }
            return try TimelineReadback.text(reply)

        case .start(let request):
            let check = try videoCheck(request)
            guard let keepFinished = check.keepFinished else {
                throw ControlError(check.reply["refusal"] as? String ?? "the video can't start")
            }
            startVideoRender(in: check.plan.folder.url, movie: check.plan.movie, keepFinished: keepFinished,
                             settings: check.plan.settings, announces: false)
            guard videoRender != nil else { throw ControlError("the video didn't start") }
            var reply = check.reply
            reply["wouldStart"] = nil
            reply["refusal"] = nil
            reply["started"] = true
            return try TimelineReadback.text(reply)

        case .status:
            return try TimelineReadback.text(await videoStatus())

        case .wait(let timeoutSeconds):
            let deadline = timeoutSeconds.map { ContinuousClock.now + .seconds($0) }
            // A wait can't see its client hang up (a script's own timeout), and would hold one
            // of the channel's few connections until the video ends: a newer wait takes over,
            // so a script that asks again and again never holds more than one.
            videoWaitTurn += 1
            let turn = videoWaitTurn
            while let video = videoRender {
                guard turn == videoWaitTurn else {
                    throw ControlError("a newer 'video wait' took over: only one waits at a time")
                }
                if let deadline, let timeoutSeconds, ContinuousClock.now >= deadline {
                    throw ControlError("still rendering after \(KeyReference.seconds(timeoutSeconds)) s "
                                       + "(\(video.framesFinished) of \(video.frames.count) frames): 'video wait' again")
                }
                try await Task.sleep(for: .milliseconds(50))
            }
            guard let run = lastVideoRun else {
                throw ControlError("no video has rendered: 'video start' first")
            }
            // A failed video is an error line, so a script's `video wait &&` stops there;
            // `video status` still gives the whole report.
            if case .failed(let message, _, let done, let total) = run.outcome {
                throw ControlError("the video failed: \(message). \(done) of \(total) frames are kept "
                                   + "('video status' has the report; 'video start' with on-existing=resume carries on)")
            }
            return try TimelineReadback.text(await videoStatus())

        case .stop(let now):
            guard let video = videoRender else { throw ControlError("no video is rendering") }
            // Making the movie has no frame to finish: Stop there is the strip's one button.
            guard now || video.isMakingMovie else {
                stopVideoRender()
                return "ok video stop (after the frame under way; 'video wait' for the report)"
            }
            stopVideoRenderNow()
            return "ok video stop now (finished frames are kept; 'video wait' for the report)"
        }
    }

    /// A request set against the timeline and its destination: the plan, the reply `video
    /// check` gives, and `keepFinished` when it may start (nil: the reply's `refusal` says why
    /// not). Throws for a request that names something that can't be: a path that doesn't suit
    /// the format, a stretch past the clip's end, a frame too big for the movie's encoder.
    private func videoCheck(_ request: VideoRequest) throws -> (plan: VideoRenderPlan, reply: [String: Any], keepFinished: Bool?) {
        let settings = request.settings
        let length = timeline.length
        guard settings.start < length else {
            throw ControlError("from=\(KeyReference.seconds(settings.start)) is at or past the clip's end "
                               + "(length \(KeyReference.seconds(length)) s)")
        }
        if let end = settings.end, end > length {
            throw ControlError("to=\(KeyReference.seconds(end)) is past the clip's end (length \(KeyReference.seconds(length)) s)")
        }
        let size = settings.pixelSize(window: viewport.renderProgress.pixelSize)
        if let maxSide = settings.movieSideLimit(exceededBy: size) {
            throw ControlError("\(settings.format.name)s can be at most \(maxSide) pixels a side, and this is "
                               + "\(size.x) × \(size.y): choose a smaller size or another format")
        }
        let (folder, movie) = try VideoRenderPlan.destination(path: request.path, format: settings.format)
        let plan = VideoRenderPlan(settings: settings, pixelSize: size, timeline: timeline, live: liveScene,
                                   folder: folder, movie: movie)

        var keepFinished: Bool?
        var refusal: String?
        if timeline.isEmpty {
            refusal = "the timeline has no keys: there is no video to render"
        } else if isRendering {
            refusal = "another render is already running"
        } else if makeFinalRender == nil {
            refusal = "renderer is not ready"
        } else {
            switch plan.decision(onExisting: request.onExisting, allowsLowDisk: request.allowsLowDisk) {
            case .success(let keep): keepFinished = keep
            case .failure(let refused): refusal = refused.description
            }
        }
        // Refused, the numbers are those of the answer given: a resume counts only the missing frames.
        let keeps = keepFinished ?? (request.onExisting == .resume && plan.contents == .sameVideo)
        let frames = plan.frames
        let contents: String
        switch plan.contents {
        case .empty: contents = "none"
        case .sameVideo: contents = "same-video"
        case .otherVideo: contents = "other-video"
        }
        let reply: [String: Any] = [
            "path": (movie ?? folder).path,
            "framesFolder": folder.path,
            "settings": [
                "format": settings.format.rawValue,
                "width": size.x,
                "height": size.y,
                "halfSize": settings.halfSize,
                "frameRate": frames.frameRate,
                "samples": settings.samples,
                // Whether it runs: at 16 samples or fewer there is nothing to adapt.
                "adaptive": settings.usesAdaptiveSampling,
                "from": frames.time(of: frames.range.lowerBound),
                "to": frames.time(of: frames.range.upperBound),
                "keepFrames": settings.format.isMovie && settings.keepFrames,
            ] as [String: Any],
            "frames": [
                "count": frames.count,
                "first": frames.range.lowerBound,
                "last": frames.range.upperBound - 1,
                "seconds": Double(frames.count) / Double(frames.frameRate),
                "toRender": plan.framesToRender(keepFinished: keeps),
            ] as [String: Any],
            "existing": [
                "frames": contents,
                "framesDone": plan.framesDone,
                "movie": plan.movieExists,
            ] as [String: Any],
            "disk": [
                "neededBytes": plan.neededBytes(keepFinished: keeps),
                "freeBytes": plan.freeBytes.map { $0 as Any } ?? NSNull(),
                "low": plan.isLowOnDisk(keepFinished: keeps),
            ] as [String: Any],
            "notes": plan.notes,
            "wouldStart": keepFinished != nil,
            "refusal": refusal.map { $0 as Any } ?? NSNull(),
        ]
        return (plan, reply, keepFinished)
    }

    /// The dialog's time estimate, from the same short trial render (a few seconds). As there,
    /// a resumed video is estimated as if every frame were rendered.
    private func videoEstimate(_ plan: VideoRenderPlan) async -> [String: Any] {
        let size = plan.pixelSize, settings = plan.settings
        let cost = await videoTrialCost(frames: ExportEstimate.trialFrames(plan.frames.range), frameRate: plan.frames.frameRate,
                                        aspect: Double(size.x) / Double(max(size.y, 1)))
        guard let cost else {
            return ["seconds": NSNull(), "note": "the trial render gave no time"]
        }
        let seconds = ExportEstimate.seconds(
            secondsPerPixelSample: cost, pixels: size, samples: settings.samples, frames: plan.frames.count,
            sixteenBit: settings.format.frameFormat != .png, movie: settings.format.isMovie, savesAtOnce: VideoRender.savesAtOnce)
        return [
            "seconds": (seconds * 10).rounded() / 10,
            "note": (settings.usesAdaptiveSampling ? "up to about " : "about ") + RenderText.duration(seconds),
        ]
    }

    /// The video under way, or how the last one ended, read back from the files it left.
    private func videoStatus() async -> [String: Any] {
        if let video = videoRender {
            return [
                "state": video.isMakingMovie ? "making-movie" : video.isStopping ? "stopping" : "rendering",
                "path": (video.movie ?? video.folder.url).path,
                "framesFolder": video.folder.url.path,
                "format": video.format.rawValue,
                "frames": video.frames.count,
                "framesDone": video.framesFinished,
                // Of this run's own work: a resumed video starts again from 0.
                "runFraction": (video.fractionDone * 1000).rounded() / 1000,
                "secondsLeft": video.secondsLeft.map { $0.rounded() as Any } ?? NSNull(),
            ]
        }
        guard let (video, outcome) = lastVideoRun else { return ["state": "idle"] }
        var report: [String: Any] = [
            "path": (video.movie ?? video.folder.url).path,
            "format": video.format.rawValue,
        ]
        switch outcome {
        case .movieSaved(let movie, _, let bytes, let framesKept):
            report["state"] = "finished"
            report["bytes"] = bytes
            report["framesFolder"] = framesKept.map { $0.path as Any } ?? NSNull()
            // Every number below is the file's own, read back now: not what was asked for.
            do {
                let found = try await MovieWriter.describe(movie)
                report["width"] = found.width
                report["height"] = found.height
                report["frameRate"] = found.frameRate
                report["seconds"] = found.seconds
                report["frames"] = found.frames
                report["codec"] = found.codec
            } catch {
                report["unverified"] = "the movie couldn't be read back: \(error.localizedDescription)"
            }
        case .finished(let folder, _):
            report["state"] = "finished"
            report["framesFolder"] = folder.path
            let found = video.folder.finishedFrames(in: video.frames.range)
            report["frames"] = found.count
            // A PNG holds no frame rate: this one is the request's, and the seconds follow from it.
            report["frameRate"] = video.frames.frameRate
            report["seconds"] = Double(found.count) / Double(video.frames.frameRate)
            if let first = found.min(), let size = Self.pixelSize(ofImageAt: video.folder.frameURL(first)) {
                report["width"] = size.x
                report["height"] = size.y
            } else {
                report["unverified"] = "no frame could be read back"
            }
        case .stopped(let folder, let done, let total):
            report["state"] = "stopped"
            report["framesFolder"] = folder.path
            report["framesDone"] = done
            report["frames"] = total
        case .failed(let message, let folder, let done, let total):
            report["state"] = "failed"
            report["error"] = message
            report["framesFolder"] = folder.path
            report["framesDone"] = done
            report["frames"] = total
        }
        return report
    }

    /// A picture file's size from its header, by ImageIO; nil if it can't be read.
    private static func pixelSize(ofImageAt url: URL) -> SIMD2<Int>? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return SIMD2(width, height)
    }
}
