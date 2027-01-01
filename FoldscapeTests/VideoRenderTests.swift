import Foundation
import Testing
@testable import Foldscape

/// Video export (step 14a): which frames and when, frame sizes, the folder's record, and the
/// frame loop: per-frame noise, resume giving the same frames, stop and cancel keeping
/// finished frames. Movies (step 14b): made from the frames, which are removed only after the
/// movie is saved, and only our own files. (The encoder itself: `MovieTests`.)
@MainActor
struct VideoRenderTests {
    static let renderer = PostTests.renderer
    nonisolated static let scene = ReferenceImageTests.scene

    /// A fresh, unique folder for one test (so parallel or overlapping runs never collide).
    /// Each test removes its own when it ends.
    static func folder(_ name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "FoldscapeVideoRenderTests-\(name)-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// One second, keys at 0 and 1 s (the camera turns), so frames differ. Made once: each key
    /// gets a new id when made, and the id is part of the timeline.
    nonisolated static let timeline: Timeline = {
        var turned = scene
        turned.camera.yaw += 20
        var timeline = Timeline(length: 1)
        _ = timeline.addKey(scene, at: 0)
        _ = timeline.addKey(turned, at: 1)
        return timeline
    }()

    /// 4 frames a second, 48 × 32, 4 samples: four tiny frames.
    nonisolated static var settings: VideoRenderSettings {
        var settings = VideoRenderSettings()
        settings.frameRate = 4
        settings.samples = 4
        return settings
    }

    static func makeFrame(_ scene: SceneModel, _ randomOffset: Int) -> FinalRender {
        FinalRender(renderer: renderer, scene: scene, width: 48, height: 32, samples: 4, randomOffset: randomOffset)
    }

    static func video(_ timeline: Timeline = timeline, in folder: URL, keepFinished: Bool = true) -> VideoRender {
        VideoRender(timeline: timeline, settings: settings, pixelSize: SIMD2(48, 32), folder: folder, keepFinished: keepFinished)
    }

    // MARK: Frames and sizes

    @Test(.tags(.model)) func framesAreEvenlySpacedAndStopBeforeTheEnd() {
        let frames = VideoFrames(frameRate: 30, length: 8, start: 0, end: 8)
        #expect(frames.range == 0..<240)
        #expect(frames.time(of: 0) == 0 && frames.time(of: 239) == 239.0 / 30)
    }

    @Test(.tags(.model)) func aStretchKeepsTheTimelinesFrameNumbers() {
        #expect(VideoFrames(frameRate: 30, length: 8, start: 2, end: 4).range == 60..<120)
        #expect(VideoFrames(frameRate: 30, length: 8, start: 7, end: 20).range == 210..<240)
        // Start at or past the end still gives one frame.
        #expect(VideoFrames(frameRate: 30, length: 8, start: 8, end: 3).range == 239..<240)
        var settings = VideoRenderSettings()
        settings.start = 1
        #expect(settings.frames(length: 3).range == 30..<90)  // end nil: to the timeline's end
    }

    @Test(.tags(.model)) func frameSizesAreEvenAndDraftsHalf() {
        var settings = VideoRenderSettings()
        settings.size = .custom
        settings.customWidth = 1001
        settings.customHeight = 601
        #expect(settings.pixelSize(window: SIMD2(800, 600)) == SIMD2(1000, 600))
        settings.size = .fixed(width: 1920, height: 1080, name: "HD")
        settings.halfSize = true
        #expect(settings.pixelSize(window: SIMD2(800, 600)) == SIMD2(960, 540))
        settings.size = .window(scale: 1)
        settings.halfSize = false
        #expect(settings.pixelSize(window: SIMD2(1443, 901)) == SIMD2(1442, 900))
    }

    // MARK: The folder

    @Test(.tags(.model)) func theFolderRecognisesItsOwnVideo() throws {
        let url = try Self.folder("recognise")
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = VideoFolder(url: url)
        let record = VideoFolder.Record(settings: Self.settings, pixelSize: SIMD2(48, 32))
        #expect(folder.contents(comparedWith: record, timeline: Self.timeline) == .empty)
        try folder.prepare(record: record, timeline: Self.timeline, scene: Self.scene)
        #expect(folder.contents(comparedWith: record, timeline: Self.timeline) == .sameVideo)
        var other = record
        other.samples = 8
        #expect(folder.contents(comparedWith: other, timeline: Self.timeline) == .otherVideo)
        // Draft settings (≤ 16 samples) record `adaptiveSampling = false` so legacy draft folders resume.
        #expect(record.adaptiveSampling == false)
        var adaptive32 = Self.settings
        adaptive32.samples = 32
        let adaptiveRecord = VideoFolder.Record(settings: adaptive32, pixelSize: SIMD2(48, 32))
        #expect(adaptiveRecord.adaptiveSampling == true)
        var uniform32 = adaptiveRecord
        uniform32.adaptiveSampling = false
        #expect(adaptiveRecord != uniform32)
        // Older video-render.json files without `adaptiveSampling` decode as false (non-adaptive).
        let legacyJSON = #"{"format":"png","frameRate":4,"height":32,"noise":"per-frame-v1","samples":4,"width":48}"#
        let legacy = try JSONDecoder().decode(VideoFolder.Record.self, from: Data(legacyJSON.utf8))
        #expect(legacy == record)
        var edited = Self.timeline
        edited.length = 2
        #expect(folder.contents(comparedWith: record, timeline: edited) == .otherVideo)
        // The timeline file is an ordinary scene file.
        #expect(try SceneFile.contents(from: Data(contentsOf: folder.sceneURL)).timeline == VideoFolder.asSaved(Self.timeline)?.timeline)
    }

    @Test(.tags(.model)) func framesWithoutARecordAreAnotherVideo() throws {
        let url = try Self.folder("stray")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data().write(to: url.appending(path: "frame_00000.png"))
        let record = VideoFolder.Record(settings: Self.settings, pixelSize: SIMD2(48, 32))
        #expect(VideoFolder(url: url).contents(comparedWith: record, timeline: Self.timeline) == .otherVideo)
    }

    /// A scene someone saved as "video.foldscape" in a folder with no frames: a render there would
    /// overwrite it, so the folder isn't empty and nothing starts without the answer Replace.
    @Test(.tags(.model)) func aSceneFileWithoutARecordIsAnotherVideo() throws {
        let url = try Self.folder("own-scene")
        defer { try? FileManager.default.removeItem(at: url) }
        let theirs = try SceneFile.data(for: SceneModel(), timeline: Timeline())
        // Spelled their way: the usual Mac disk ignores case, so this is the file a render writes.
        let theirURL = url.appending(path: "Video.foldscape")
        try theirs.write(to: theirURL)
        let plan = VideoRenderPlan(settings: Self.settings, pixelSize: SIMD2(48, 32), timeline: Self.timeline,
                                   live: SceneModel(), folder: url, movie: nil)
        #expect(plan.contents == .otherVideo)
        #expect(throws: VideoRenderPlan.Refusal.self) { try plan.decision(onExisting: nil, allowsLowDisk: true).get() }
        #expect(throws: VideoRenderPlan.Refusal.self) { try plan.decision(onExisting: .resume, allowsLowDisk: true).get() }
        #expect(try Data(contentsOf: theirURL) == theirs)
    }

    // MARK: Rendering

    @Test(.tags(.gpu)) func rendersEveryFrameAsAPNGWithItsScene() async throws {
        let url = try Self.folder("render")
        defer { try? FileManager.default.removeItem(at: url) }
        let video = Self.video(in: url)
        try await video.run(makeFrame: Self.makeFrame)
        #expect(video.framesDone == 4 && video.fractionDone == 1)
        #expect(video.outcome(error: nil) == .finished(url, frames: 4))
        for frame in 0..<4 {
            let file = VideoFolder(url: url).frameURL(frame)
            #expect(PixelImage(contentsOf: file) != nil)
            #expect(try SceneFile.scene(fromImageAt: file) == Self.timeline.scene(at: Double(frame) / 4))
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: url.path)
        #expect(names.contains { $0.contains("partial") } == false)
    }

    /// The same scene in two frames gets different noise, and the same frame always the same.
    @Test(.tags(.gpu)) func noiseChangesEveryFrame() async throws {
        var still = Timeline(length: 1)
        _ = still.addKey(Self.scene, at: 0)
        let url = try Self.folder("noise")
        defer { try? FileManager.default.removeItem(at: url) }
        try await Self.video(still, in: url).run(makeFrame: Self.makeFrame)
        let folder = VideoFolder(url: url)
        let first = PixelImage(contentsOf: folder.frameURL(0))?.bytes
        let second = PixelImage(contentsOf: folder.frameURL(1))?.bytes
        #expect(first != nil && first != second)
    }

    /// A resumed video renders only the missing frames, and they come out identical.
    @Test(.tags(.gpu)) func resumeGivesTheSameFrames() async throws {
        let url = try Self.folder("resume")
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = VideoFolder(url: url)
        try await Self.video(in: url).run(makeFrame: Self.makeFrame)
        let original = PixelImage(contentsOf: folder.frameURL(2))?.bytes
        try FileManager.default.removeItem(at: folder.frameURL(2))

        let resumed = Self.video(in: url)
        #expect(resumed.framesToRender == [2])
        #expect(resumed.framesFinished == 3)
        try await resumed.run(makeFrame: Self.makeFrame)
        #expect(original != nil && PixelImage(contentsOf: folder.frameURL(2))?.bytes == original)
        #expect(Self.video(in: url, keepFinished: false).framesToRender == [0, 1, 2, 3])
    }

    @Test(.tags(.gpu)) func stopFinishesTheFrameUnderWay() async throws {
        let url = try Self.folder("stop")
        defer { try? FileManager.default.removeItem(at: url) }
        let video = Self.video(in: url)
        var made = 0
        try await video.run(makeFrame: { scene, offset in
            made += 1
            if made == 2 { video.stop() }
            return Self.makeFrame(scene, offset)
        })
        #expect(video.framesDone == 2)
        #expect(VideoFolder(url: url).finishedFrames(in: 0..<4) == [0, 1])
        #expect(video.outcome(error: nil) == .stopped(url, framesDone: 2, frames: 4))
        let error = CocoaError(.fileWriteOutOfSpace)
        #expect(video.outcome(error: error) == .failed(error.localizedDescription, url, framesDone: 2, frames: 4))
    }

    /// Replacing another video's frames, stopped early: the old video's frames are gone, so none
    /// passes for one of the new video's and a later Resume can't join two videos. Frames outside
    /// the stretch stay.
    @Test(.tags(.gpu)) func replaceThenStopLeavesOnlyTheNewFrames() async throws {
        let url = try Self.folder("replace")
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = VideoFolder(url: url)
        var other = Self.settings
        other.samples = 8
        try folder.prepare(record: VideoFolder.Record(settings: other, pixelSize: SIMD2(48, 32)),
                           timeline: Self.timeline, scene: Self.scene)
        for frame in 0..<6 { try Data("old".utf8).write(to: folder.frameURL(frame)) }

        let video = Self.video(in: url, keepFinished: false)
        var made = 0
        try await video.run(makeFrame: { scene, offset in
            made += 1
            if made == 2 { video.stop() }
            return Self.makeFrame(scene, offset)
        })
        #expect(folder.finishedFrames(in: 0..<6) == [0, 1, 4, 5])
        #expect(video.framesFinished == 2)
        #expect(video.outcome(error: nil) == .stopped(url, framesDone: 2, frames: 4))
        #expect(Self.video(in: url).framesToRender == [2, 3])
        // Stopped is stopped, whatever files turn up: this run didn't render them.
        for frame in 2..<4 { try Data("old".utf8).write(to: folder.frameURL(frame)) }
        #expect(video.outcome(error: nil) != .finished(url, frames: 4))
    }

    /// Stop Now (cancel) keeps finished frames, leaves no partial file, and an old partial
    /// file from a crash is cleared on the next run. Cancelled while the fourth frame starts,
    /// the first three may still be being written (export timing b): their saves finish.
    @Test(.tags(.gpu)) func cancelKeepsFinishedFrames() async throws {
        let url = try Self.folder("cancel")
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = VideoFolder(url: url)
        try Data().write(to: folder.partialURL(3))
        // Someone else's file is not ours to clear, whatever its name.
        try Data().write(to: url.appending(path: "notes.partial.txt"))
        let video = Self.video(in: url)
        var made = 0
        let task = Task {
            try await video.run(makeFrame: { scene, offset in
                made += 1
                if made == 4 { withUnsafeCurrentTask { $0?.cancel() } }
                return Self.makeFrame(scene, offset)
            })
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(folder.finishedFrames(in: 0..<4) == [0, 1, 2])
        let names = try FileManager.default.contentsOfDirectory(atPath: url.path)
        #expect(names.filter { $0.contains("partial") } == ["notes.partial.txt"])
    }

    /// A frame that can't be written ends the video at the next frame, not three frames
    /// later when its save would next be looked at (export timing b).
    @Test(.tags(.gpu)) func aFailedSaveStopsTheNextFrame() async throws {
        let url = try Self.folder("failedSave")
        defer { try? FileManager.default.removeItem(at: url) }
        let fileManager = FileManager.default
        defer { try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path) }
        let video = Self.video(in: url)
        var made = 0
        await #expect(throws: (any Error).self) {
            try await video.run(makeFrame: { scene, offset in
                made += 1
                // After the folder is prepared: no frame can be written from here on.
                if made == 1 { try? fileManager.setAttributes([.posixPermissions: 0o555], ofItemAtPath: url.path) }
                return Self.makeFrame(scene, offset)
            })
        }
        #expect(made <= 2)
        #expect(video.framesDone == 0)
    }

    // MARK: Movies (14b)

    nonisolated static func settings(_ format: VideoRenderSettings.Format, keepFrames: Bool = false) -> VideoRenderSettings {
        var settings = settings
        settings.format = format
        settings.keepFrames = keepFrames
        return settings
    }

    static func movieVideo(_ format: VideoRenderSettings.Format, keepFrames: Bool = false, in url: URL) -> (VideoRender, URL) {
        let movie = url.appending(path: "clip.\(format.movieExtension)")
        let video = VideoRender(timeline: timeline, settings: settings(format, keepFrames: keepFrames), pixelSize: SIMD2(48, 32),
                                folder: VideoFolder.framesFolder(forMovie: movie), movie: movie, keepFinished: true)
        return (video, movie)
    }

    @Test(.tags(.gpu)) func aMovieIsSavedAndItsFramesRemoved() async throws {
        let url = try Self.folder("movie")
        defer { try? FileManager.default.removeItem(at: url) }
        let (video, movie) = Self.movieVideo(.h264, in: url)
        #expect(video.folder.url.lastPathComponent == "clip frames")
        try await video.run(makeFrame: Self.makeFrame)
        #expect(video.movieSaved)
        try await MovieWriter.check(movie, frames: 4, frameRate: 4)
        guard case .movieSaved(movie, 4, let bytes, nil) = video.outcome(error: nil) else {
            Issue.record("not reported as a saved movie without frames: \(video.outcome(error: nil))")
            return
        }
        #expect(bytes > 0)
        // Only the movie is left: frames, record, timeline and the folder are gone.
        #expect(try FileManager.default.contentsOfDirectory(atPath: url.path) == ["clip.mp4"])
    }

    @Test(.tags(.gpu)) func keepFramesKeepsThem() async throws {
        let url = try Self.folder("keep")
        defer { try? FileManager.default.removeItem(at: url) }
        let (video, movie) = Self.movieVideo(.hevc10, keepFrames: true, in: url)
        try await video.run(makeFrame: Self.makeFrame)
        #expect(FileManager.default.fileExists(atPath: movie.path))
        guard case .movieSaved(movie, 4, _, video.folder.url) = video.outcome(error: nil) else {
            Issue.record("not reported as a saved movie with its frames: \(video.outcome(error: nil))")
            return
        }
        #expect(video.folder.finishedFrames(in: 0..<4).count == 4)
        // A rendered frame, read back colour-managed, is neither lighter nor darker than its
        // PNG on average (a gamma or colour tag shift would bias every channel; compression of
        // this tiny 4-sample frame only adds noise). `MovieTests` checks greys and colours exactly.
        let back = try await MovieTests.readBack(movie, frame: 1)
        let png = try #require(PixelImage(contentsOf: video.folder.frameURL(1)))
        for c in 0..<3 {
            var bias = 0
            for i in stride(from: c, to: png.bytes.count, by: 4) { bias += Int(back.bytes[i]) - Int(png.bytes[i]) }
            #expect(abs(Double(bias) / Double(48 * 32)) < 1.5, "channel \(c)")
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: video.folder.url.path)
        #expect(names.contains { $0.contains("partial") } == false)

        // A movie of the second half to the same path, Keep frames off: the kept set stays
        // whole (removing the stretch's frames would cut a hole in it), and the report says
        // the frames are still there.
        var half = Self.settings(.hevc10)
        half.start = 0.5
        let stretch = VideoRender(timeline: Self.timeline, settings: half, pixelSize: SIMD2(48, 32),
                                  folder: video.folder.url, movie: movie, keepFinished: true)
        #expect(stretch.frames.range == 2..<4 && stretch.framesToRender.isEmpty)
        try await stretch.run(makeFrame: Self.makeFrame)
        try await MovieWriter.check(movie, frames: 2, frameRate: 4)
        #expect(video.folder.finishedFrames(in: 0..<4).count == 4)
        guard case .movieSaved(movie, 2, _, video.folder.url) = stretch.outcome(error: nil) else {
            Issue.record("the stretch's frames are not reported as kept: \(stretch.outcome(error: nil))")
            return
        }
    }

    /// Frames already rendered (here as a PNG 16-bit sequence, the same frames ProRes uses)
    /// go straight to the movie; Stop while making it keeps every frame and leaves no movie.
    @Test(.tags(.gpu)) func finishedFramesGoStraightToTheMovieAndStopKeepsThem() async throws {
        let url = try Self.folder("straight")
        defer { try? FileManager.default.removeItem(at: url) }
        let movie = url.appending(path: "clip.mov")
        let frames = VideoFolder.framesFolder(forMovie: movie)
        try await VideoRender(timeline: Self.timeline, settings: Self.settings(.png16), pixelSize: SIMD2(48, 32),
                              folder: frames, keepFinished: true).run(makeFrame: Self.makeFrame)

        let (stopped, _) = Self.movieVideo(.prores, in: url)
        #expect(stopped.framesToRender.isEmpty)
        let task = Task { try await stopped.run(makeFrame: Self.makeFrame) }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(FileManager.default.fileExists(atPath: movie.path) == false)
        #expect(VideoFolder(url: frames).finishedFrames(in: 0..<4).count == 4)
        let names = try FileManager.default.contentsOfDirectory(atPath: frames.path)
        #expect(names.contains { $0.contains("partial") } == false)

        let (video, _) = Self.movieVideo(.prores, in: url)
        try await video.run(makeFrame: { _, _ in Issue.record("rendered a frame again"); return Self.makeFrame(Self.scene, 0) })
        #expect(video.movieSaved && FileManager.default.fileExists(atPath: movie.path))
    }

    /// Removing frames touches only our files: other files keep the folder, and frames outside
    /// the movie's stretch keep the record too.
    @Test(.tags(.model)) func removingFramesTouchesOnlyOurFiles() throws {
        let url = try Self.folder("remove")
        defer { try? FileManager.default.removeItem(at: url) }
        let folder = VideoFolder(url: url)
        try folder.prepare(record: VideoFolder.Record(settings: Self.settings, pixelSize: SIMD2(48, 32)),
                           timeline: Self.timeline, scene: Self.scene)
        for frame in 0..<6 { try Data().write(to: folder.frameURL(frame)) }
        try Data().write(to: url.appending(path: "notes.txt"))

        try folder.removeFrames(0..<4)
        var names = Set(try FileManager.default.contentsOfDirectory(atPath: url.path))
        #expect(names == ["frame_00004.png", "frame_00005.png", VideoFolder.recordFileName, VideoFolder.sceneFileName, "notes.txt"])

        try folder.removeFrames(4..<6)
        names = Set(try FileManager.default.contentsOfDirectory(atPath: url.path))
        #expect(names == ["notes.txt"])

        try FileManager.default.removeItem(at: url.appending(path: "notes.txt"))
        try Data().write(to: url.appending(path: ".DS_Store"))
        try folder.removeFrames(0..<6)
        #expect(FileManager.default.fileExists(atPath: url.path) == false)
    }
}
