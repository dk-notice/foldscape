import Foundation
import Testing
@testable import Foldscape

nonisolated private func makeVideoTempDir() throws -> URL {
    // A space in the name: a video's path is the one argument that may hold them.
    let url = FileManager.default.temporaryDirectory.appending(path: "Foldscape video \(UUID().uuidString.prefix(8))")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Step 65g: `video check|start <path> [name=value …]` as the parser reads it.
@Suite(.tags(.model))
nonisolated struct VideoRequestTests {
    @Test func aPathWithSpacesKeepsItsOptionsApart() throws {
        var expected = VideoRequest(path: "/tmp/My Clips/six second loop.mp4")
        expected.settings.format = .h264
        expected.settings.size = .custom
        expected.settings.customWidth = 1280
        expected.settings.customHeight = 720
        expected.settings.frameRate = 24
        expected.settings.start = 1
        expected.settings.end = 4.5
        expected.onExisting = .resume
        expected.allowsLowDisk = true
        let line = "video start /tmp/My Clips/six second loop.mp4 format=h264 size=1280x720 fps=24 from=1 to=4.5 "
            + "on-existing=resume low-disk=allow"
        #expect(try ControlCommand.parse(line).get() == .video(.start(expected)))

        // Left out, an option is the dialog's own default, whatever the dialog holds now.
        let plain = try VideoRequest(parsing: "\"/tmp/frames here\"")
        #expect(plain.path == "/tmp/frames here")
        #expect(plain.settings == VideoRenderSettings() && plain.onExisting == nil && !plain.allowsLowDisk)

        var named = VideoRequest(path: "/tmp/a=b/out")
        named.settings.size = .fixed(width: 1280, height: 720, name: "720p")
        named.settings.halfSize = true
        named.settings.adaptiveSampling = false
        named.settings.samples = 8
        named.wantsEstimate = true
        #expect(try ControlCommand.parse("video check /tmp/a=b/out size=720p half=on adaptive=off samples=8 estimate=on").get()
                == .video(.check(named)))
        #expect(try VideoRequest(parsing: "/tmp/out size=window2x").settings.size == .window(scale: 2))

        #expect(try ControlCommand.parse("video status").get() == .video(.status))
        #expect(try ControlCommand.parse("video wait").get() == .video(.wait(timeoutSeconds: nil)))
        #expect(try ControlCommand.parse("video wait 90").get() == .video(.wait(timeoutSeconds: 90)))
        #expect(try ControlCommand.parse("video stop").get() == .video(.stop(now: false)))
        #expect(try ControlCommand.parse("video stop now").get() == .video(.stop(now: true)))
    }

    /// A misspelled option is an error, never part of the path: it would name a folder.
    @Test(arguments: [
        "video",
        "video start",
        "video start format=h264",
        "video start /tmp/out sampels=32",
        "video start /tmp/out samples=33",
        "video start /tmp/out fps=23.976",
        "video start /tmp/out format=gif",
        "video start /tmp/out size=1280",
        "video start /tmp/out size=8x8",
        "video start /tmp/out half=yes",
        "video start /tmp/out from=-1",
        "video start /tmp/out from=3 to=3",
        "video start /tmp/out fps=24 fps=30",
        "video start /tmp/out keep-frames=on",
        "video start /tmp/out on-existing=overwrite",
        "video start /tmp/out low-disk=on",
        "video start /tmp/out estimate=on",
        "video wait 0",
        "video wait soon",
        "video stop later",
        "video status now",
    ])
    func refusesWhatItCantRead(line: String) {
        if case .success(let command) = ControlCommand.parse(line) {
            Issue.record("Expected failure for '\(line)', parsed \(command)")
        }
    }
}

/// Step 65g: what stands between a video and its start, which the Render Video dialog asks
/// about and `video start` wants answered on its line.
@Suite(.tags(.model))
nonisolated struct VideoRenderPlanTests {
    static let size = SIMD2(48, 32)

    static func plan(_ settings: VideoRenderSettings = VideoRenderTests.settings, in folder: URL, movie: URL? = nil) -> VideoRenderPlan {
        VideoRenderPlan(settings: settings, pixelSize: size, timeline: VideoRenderTests.timeline, live: VideoRenderTests.scene,
                        folder: folder, movie: movie)
    }

    static func refusal(_ result: Result<Bool, VideoRenderPlan.Refusal>) -> String? {
        if case .failure(let refusal) = result { return refusal.description }
        return nil
    }

    @Test func anAnswerIsNeededWhereTheDialogWouldAsk() throws {
        let url = try makeVideoTempDir()
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = VideoFolder(url: url.appending(path: "frames"))
        let settings = VideoRenderTests.settings

        // Nothing there: no question, and an answer given anyway is no error.
        var plan = Self.plan(in: folder.url)
        #expect(plan.contents == .empty)
        for answer in [nil] + VideoRenderPlan.OnExisting.allCases.map(Optional.some) {
            #expect(try plan.decision(onExisting: answer, allowsLowDisk: false).get() == false)
        }

        // Two of this video's four frames: Resume or Render All Again.
        try folder.prepare(record: VideoFolder.Record(settings: settings, pixelSize: Self.size),
                           timeline: VideoRenderTests.timeline, scene: VideoRenderTests.scene)
        for frame in 0..<2 { try Data().write(to: folder.frameURL(frame)) }
        plan = Self.plan(in: folder.url)
        #expect(plan.contents == .sameVideo && plan.framesDone == 2)
        #expect(Self.refusal(plan.decision(onExisting: nil, allowsLowDisk: false))?.contains("on-existing=resume") == true)
        #expect(try plan.decision(onExisting: .resume, allowsLowDisk: false).get() == true)
        #expect(try plan.decision(onExisting: .restart, allowsLowDisk: false).get() == false)
        #expect(try plan.decision(onExisting: .replace, allowsLowDisk: false).get() == false)
        // A resume needs room for the missing frames only.
        #expect(plan.framesToRender(keepFinished: true) == 2)
        #expect(plan.neededBytes(keepFinished: true) == 2 * 48 * 32 * 3 && plan.neededBytes(keepFinished: false) == 4 * 48 * 32 * 3)

        // Too little disk asks even after the first answer; an unknown amount never does.
        plan.freeBytes = 2 * 48 * 32 * 3
        #expect(try plan.decision(onExisting: .resume, allowsLowDisk: false).get() == true)
        #expect(Self.refusal(plan.decision(onExisting: .restart, allowsLowDisk: false))?.contains("low-disk=allow") == true)
        #expect(try plan.decision(onExisting: .restart, allowsLowDisk: true).get() == false)
        plan.freeBytes = nil
        #expect(plan.isLowOnDisk(keepFinished: false) == false)

        // Another video's frames (other samples): only Replace, and neither same-video answer.
        var other = settings
        other.samples = 8
        plan = Self.plan(other, in: folder.url)
        #expect(plan.contents == .otherVideo)
        for answer in [nil, VideoRenderPlan.OnExisting.resume, .restart] {
            #expect(Self.refusal(plan.decision(onExisting: answer, allowsLowDisk: false))?.contains("on-existing=replace") == true)
        }
        #expect(try plan.decision(onExisting: .replace, allowsLowDisk: false).get() == false)
        // Replacing its first half-second leaves the other video's second frame, which the reply notes.
        #expect(plan.notes.isEmpty)
        other.end = 0.25
        plan = Self.plan(other, in: folder.url)
        #expect(plan.frames.range == 0..<1 && plan.framesOutsideStretch == 1)
        #expect(plan.notes.count == 1 && plan.notes[0].contains("empty folder"))

        // A saved movie whose frames were removed: there is nothing to resume, only to render again.
        let movie = url.appending(path: "clip.mp4")
        try Data().write(to: movie)
        var movieSettings = settings
        movieSettings.format = .h264
        plan = Self.plan(movieSettings, in: VideoFolder.framesFolder(forMovie: movie), movie: movie)
        #expect(plan.contents == .empty && plan.movieExists)
        #expect(Self.refusal(plan.decision(onExisting: nil, allowsLowDisk: false))?.contains("on-existing=restart") == true)
        #expect(Self.refusal(plan.decision(onExisting: .resume, allowsLowDisk: false))?.contains("on-existing=restart") == true)
        #expect(try plan.decision(onExisting: .restart, allowsLowDisk: false).get() == false)
        #expect(plan.neededBytes(keepFinished: false) > 4 * 48 * 32 * 3)  // the frames, and the movie
        // Part of the clip to that path: what the old movie held isn't known, so the refusal
        // and the note say what the new one will.
        #expect(plan.isWholeClip && plan.notes.isEmpty)
        var partSettings = movieSettings
        partSettings.start = 0.5
        let part = Self.plan(partSettings, in: VideoFolder.framesFolder(forMovie: movie), movie: movie)
        #expect(!part.isWholeClip && part.notes.count == 1)
        #expect(Self.refusal(part.decision(onExisting: nil, allowsLowDisk: false))?.contains("with one of frames 2–3 (0.5 s) only") == true)

        // A saved movie whose frames were kept, then its second half to the same path: the
        // 4-frame movie would be replaced by a 2-frame one, which Resume doesn't agree to.
        let kept = VideoFolder(url: VideoFolder.framesFolder(forMovie: movie))
        try kept.prepare(record: VideoFolder.Record(settings: movieSettings, pixelSize: Self.size),
                         timeline: VideoRenderTests.timeline, scene: VideoRenderTests.scene)
        for frame in 0..<4 { try Data().write(to: kept.frameURL(frame)) }
        plan = Self.plan(movieSettings, in: kept.url, movie: movie)
        #expect(plan.contents == .sameVideo && !plan.replacesALongerMovie && plan.notes.isEmpty)
        #expect(try plan.decision(onExisting: .resume, allowsLowDisk: false).get() == true)  // the whole clip again
        movieSettings.start = 0.5
        plan = Self.plan(movieSettings, in: kept.url, movie: movie)
        #expect(plan.contents == .sameVideo && plan.framesOutsideStretch == 2 && plan.replacesALongerMovie)
        for answer in [nil, VideoRenderPlan.OnExisting.resume] {
            let refusal = Self.refusal(plan.decision(onExisting: answer, allowsLowDisk: false))
            #expect(refusal?.contains("frames 2–3 (0.5 s) only") == true && refusal?.contains("on-existing=restart") == true)
        }
        // The same with the other frames' names in capitals (a copy through another system):
        // the usual Mac disk ignores case, so they are still this video's frames.
        for frame in 0..<2 {
            let capitals = kept.url.appending(path: kept.frameURL(frame).lastPathComponent.uppercased())
            try FileManager.default.moveItem(at: kept.frameURL(frame), to: capitals)
        }
        plan = Self.plan(movieSettings, in: kept.url, movie: movie)
        #expect(plan.framesOutsideStretch == 2 && plan.replacesALongerMovie)
        #expect(try plan.decision(onExisting: .restart, allowsLowDisk: false).get() == false)
        #expect(plan.notes.count == 1 && plan.notes[0].contains("is replaced by one of frames 2–3"))
    }

    @Test func aDestinationMustSuitItsFormat() throws {
        let url = try makeVideoTempDir()
        defer { try? FileManager.default.removeItem(at: url) }
        let file = url.appending(path: "notes.txt")
        try Data().write(to: file)
        func destination(_ name: String, _ format: VideoRenderSettings.Format) throws -> (folder: URL, movie: URL?) {
            try VideoRenderPlan.destination(path: url.appending(path: name).path, format: format)
        }

        // A sequence goes in a folder, there already or not.
        #expect(try destination("new frames", .png).folder.lastPathComponent == "new frames")
        #expect(try destination("new frames", .png16).movie == nil)
        #expect(try VideoRenderPlan.destination(path: url.path, format: .png).folder.path == url.standardizedFileURL.path)
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("notes.txt", .png) }
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("clip.mp4", .png) }  // a forgotten format=
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("missing/frames", .png) }

        // A movie is a file of its own kind, its frames in a folder beside it.
        let movie = try destination("my clip.mp4", .h264)
        #expect(movie.movie?.lastPathComponent == "my clip.mp4" && movie.folder.lastPathComponent == "my clip frames")
        #expect(try destination("clip.MOV", .prores).movie != nil)
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("clip.mov", .hevc10) }
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("clip", .h264) }
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("missing/clip.mp4", .h264) }
        try FileManager.default.createDirectory(at: url.appending(path: "folder.mp4"), withIntermediateDirectories: true)
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("folder.mp4", .h264) }
        try Data().write(to: url.appending(path: "taken frames"))
        #expect(throws: VideoRenderPlan.Refusal.self) { try destination("taken.mp4", .h264) }
    }
}

/// Step 65g: the `video` commands on an `AppState`, through `respondToControl`, the route a
/// script's command takes, with a real renderer making tiny frames.
@MainActor
struct ControlVideoTests {
    let state = AppState.forTests()
    let folder: URL

    init() throws {
        state.undoManager = UndoManager.groupedByHand()
        folder = try makeVideoTempDir()
    }

    /// One second, the camera turning from a key at 0 s to one at 1 s, keyed as a script would.
    private func makeClip() async {
        _ = await state.respondToControl("length 1")
        _ = await state.respondToControl("key add all@0")
        _ = await state.respondToControl(#"key add camera@1 {"camera":{"yaw":20}}"#)
        #expect(state.timeline.track(.camera).keys.count == 2 && state.timeline.length == 1)
    }

    /// Frames from a real renderer; `onFrame` is told each frame this makes, counted from 1.
    private func useRenderer(onFrame: @escaping (Int) -> Void = { _ in }) {
        var made = 0
        state.makeFinalRender = { scene, size, samples, randomOffset, adaptive in
            made += 1
            onFrame(made)
            return FinalRender(renderer: ReferenceImageTests.renderer, scene: scene, width: size.x, height: size.y,
                               samples: samples, randomOffset: randomOffset, adaptiveSampling: adaptive)
        }
    }

    private func json(_ command: String, sourceLocation: SourceLocation = #_sourceLocation) async throws -> [String: Any] {
        try await state.controlJSON(command, sourceLocation: sourceLocation)
    }

    /// The acceptance demo in small: a movie to a path with spaces, stopped, refused until
    /// told what to do with the frames there, resumed, and reported from the file itself.
    @Test(.tags(.gpu)) func aMovieIsStoppedResumedAndReportedFromItsFile() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        await makeClip()
        let movie = folder.appending(path: "six second loop.mp4")
        let line = "\(movie.path) format=h264 size=48x32 fps=24 samples=8 to=0.25"
        useRenderer()

        let check = try await json("video check \(line)")
        #expect(check["wouldStart"] as? Bool == true && check["refusal"] is NSNull)
        #expect(check["path"] as? String == movie.path)
        #expect(check["framesFolder"] as? String == folder.appending(path: "six second loop frames").path)
        let frames = try #require(check["frames"] as? [String: Any])
        #expect(frames["count"] as? Int == 6 && frames["first"] as? Int == 0 && frames["last"] as? Int == 5)
        let settings = try #require(check["settings"] as? [String: Any])
        #expect(settings["width"] as? Int == 48 && settings["frameRate"] as? Int == 24 && settings["to"] as? Double == 0.25)
        #expect(settings["adaptive"] as? Bool == false)  // asked for by default, but not at 8 samples
        #expect(FileManager.default.fileExists(atPath: movie.path) == false && state.videoRender == nil)

        // Stopped during the second frame, by the command.
        let state = state
        useRenderer { made in
            if made == 2 { Task { _ = await state.respondToControl("video stop") } }
        }
        #expect(try await json("video start \(line)")["started"] as? Bool == true)
        #expect(try await json("video status")["state"] as? String == "rendering")
        #expect(await state.respondToControl("video start \(line)") == "error: another render is already running")
        let stopped = try await json("video wait 60")
        let done = try #require(stopped["framesDone"] as? Int)
        #expect(stopped["state"] as? String == "stopped" && (2...5).contains(done) && stopped["frames"] as? Int == 6)
        #expect(FileManager.default.fileExists(atPath: movie.path) == false)
        // The channel's video is told by `video status`: no banner is left, nor the dialog's settings changed.
        #expect(state.videoRenderOutcome == nil && state.videoRenderSettings == VideoRenderSettings())

        // The same line again is refused whole until it says what to do with the frames there.
        let refused = await state.respondToControl("video start \(line)")
        #expect(refused.hasPrefix("error: \(done) of 6 frames") && refused.contains("on-existing=resume"))
        #expect(state.videoRender == nil)

        var resumed = 0
        useRenderer { resumed = $0 }
        let again = try await json("video start \(line) on-existing=resume")
        #expect((again["frames"] as? [String: Any])?["toRender"] as? Int == 6 - done)
        let report = try await json("video wait")
        #expect(resumed == 6 - done)
        #expect(report["state"] as? String == "finished" && report["path"] as? String == movie.path)
        #expect(report["format"] as? String == "h264" && report["codec"] as? String == "avc1")
        #expect(report["width"] as? Int == 48 && report["height"] as? Int == 32)
        #expect(report["frames"] as? Int == 6 && report["frameRate"] as? Double == 24 && report["seconds"] as? Double == 0.25)
        #expect(report["framesFolder"] is NSNull && report["unverified"] == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["six second loop.mp4"])

        // The movie is there now and its frames are gone: nothing to resume, only to render again.
        #expect(await state.respondToControl("video start \(line)").contains("on-existing=restart"))
        #expect(await state.respondToControl("video start \(line) on-existing=resume").contains("no frames are left"))
    }

    /// The other formats each to their own kind of path, and a folder that holds another
    /// video's frames.
    @Test(.tags(.gpu)) func everyFormatRendersAndAnotherVideosFramesNeedReplace() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        await makeClip()
        useRenderer()
        let options = "size=48x32 fps=24 samples=8 to=0.125"
        for (format, codec) in [("hevc10", "hvc1"), ("prores", "apch")] {
            let kind = try #require(VideoRenderSettings.Format(rawValue: format))
            let movie = folder.appending(path: "clip \(format).\(kind.movieExtension)")
            _ = try await json("video start \(movie.path) format=\(format) \(options) keep-frames=on")
            let report = try await json("video wait")
            #expect(report["state"] as? String == "finished" && report["codec"] as? String == codec, "\(format)")
            #expect(report["frames"] as? Int == 3 && report["width"] as? Int == 48, "\(format)")
            let kept = try #require(report["framesFolder"] as? String, "\(format)")
            #expect(VideoFolder(url: URL(fileURLWithPath: kept)).finishedFrames(in: 0..<3).count == 3, "\(format)")
        }

        let frames = folder.appending(path: "png frames")
        _ = try await json("video start \(frames.path) \(options)")
        var report = try await json("video wait")
        #expect(report["state"] as? String == "finished" && report["path"] as? String == frames.path)
        #expect(report["frames"] as? Int == 3 && report["width"] as? Int == 48 && report["height"] as? Int == 32)
        #expect(report["seconds"] as? Double == 0.125 && report["framesFolder"] as? String == frames.path)

        // The 16-bit sequence is another video: refused under either same-video answer.
        let other = "video start \(frames.path) format=png16 \(options)"
        let check = try await json("video check \(frames.path) format=png16 \(options)")
        #expect(check["wouldStart"] as? Bool == false && (check["existing"] as? [String: Any])?["frames"] as? String == "other-video")
        #expect(await state.respondToControl(other).contains("on-existing=replace"))
        #expect(await state.respondToControl(other + " on-existing=resume").contains("on-existing=replace"))
        #expect(VideoFolder(url: frames).finishedFrames(in: 0..<3).count == 3)
        _ = try await json(other + " on-existing=replace")
        report = try await json("video wait")
        #expect(report["state"] as? String == "finished" && report["format"] as? String == "png16" && report["frames"] as? Int == 3)
    }

    /// A frame that can't be written: `video wait` is an error, the report says what is kept,
    /// and the same video then resumes.
    @Test(.tags(.gpu)) func aFailedVideoIsAnErrorThenResumes() async throws {
        let fileManager = FileManager.default
        let frames = folder.appending(path: "locked")
        defer {
            try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: frames.path)
            try? fileManager.removeItem(at: folder)
        }
        await makeClip()
        // After the folder is prepared: no frame can be written from here on.
        useRenderer { made in
            if made == 1 { try? fileManager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: frames.path) }
        }
        let line = "video start \(frames.path) size=48x32 fps=24 samples=8 to=0.125"
        _ = try await json(line)
        let failed = await state.respondToControl("video wait")
        #expect(failed.hasPrefix("error: the video failed") && failed.contains("0 of 3 frames are kept"))
        let report = try await json("video status")
        #expect(report["state"] as? String == "failed" && report["framesDone"] as? Int == 0 && report["error"] is String)

        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: frames.path)
        useRenderer()
        _ = try await json(line + " on-existing=resume")
        #expect(try await json("video wait")["state"] as? String == "finished")
        #expect(VideoFolder(url: frames).finishedFrames(in: 0..<3).count == 3)
    }

    /// A wait whose client gave up can't tell: a newer one takes over from it, so waits never
    /// pile up on the channel's few connections. The newest waits out its own timeout.
    @Test(.tags(.model)) func onlyTheNewestWaitGoesOnWaiting() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        // A video that never ends: made, not run.
        state.videoRender = VideoRender(timeline: VideoRenderTests.timeline, settings: VideoRenderTests.settings,
                                        pixelSize: SIMD2(48, 32), folder: folder.appending(path: "frames"), keepFinished: true)
        let state = state
        let older = Task { await state.respondToControl("video wait") }
        while state.videoWaitTurn == 0 { await Task.yield() }
        let newer = await state.respondToControl("video wait 1")
        #expect(await older.value == "error: a newer 'video wait' took over: only one waits at a time")
        #expect(newer.hasPrefix("error: still rendering after 1 s (0 of 4 frames)"))
        // Nor is a time estimate's trial render run beside another render.
        let check = try await json("video check \(folder.path)/other estimate=on")
        #expect((check["estimate"] as? [String: Any])?["note"] as? String == "not measured while a render is running")
        state.videoRender = nil
    }

    /// What can't start says why, and renders nothing.
    @Test(.tags(.model)) func aVideoThatCantStartSaysWhy() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let frames = folder.appending(path: "frames").path
        #expect(try await json("video status")["state"] as? String == "idle")
        #expect(await state.respondToControl("video stop") == "error: no video is rendering")
        #expect(await state.respondToControl("video wait") == "error: no video has rendered: 'video start' first")

        var check = try await json("video check \(frames)")
        #expect(check["wouldStart"] as? Bool == false && (check["refusal"] as? String)?.contains("no keys") == true)
        #expect(await state.respondToControl("video start \(frames)") == "error: the timeline has no keys: there is no video to render")

        await makeClip()
        check = try await json("video check \(frames)")
        #expect(check["refusal"] as? String == "renderer is not ready")
        // The default: HD at 30 frames a second, the whole clip.
        #expect((check["frames"] as? [String: Any])?["count"] as? Int == 30)
        #expect((check["settings"] as? [String: Any])?["width"] as? Int == 1920)
        #expect((check["disk"] as? [String: Any])?["neededBytes"] as? Int == 30 * 1920 * 1080 * 3)

        #expect(await state.respondToControl("video check \(frames) from=1").contains("past the clip's end"))
        #expect(await state.respondToControl("video check \(frames) to=1.5").contains("past the clip's end"))
        #expect(await state.respondToControl("video check \(folder.path)/clip.mp4 format=h264 size=4098x16").contains("at most 4096"))
        #expect(await state.respondToControl("video check \(folder.path)/clip.mov format=h264").hasPrefix("error:"))
        #expect(FileManager.default.fileExists(atPath: frames) == false && state.videoRender == nil)
    }
}
