import Foundation
import Testing
@testable import Foldscape

/// Video export (step 14a): which frames and when, frame sizes, the folder's record, and the
/// frame loop: per-frame noise, resume giving the same frames, stop and cancel keeping
/// finished frames.
@MainActor
struct VideoRenderTests {
    static let renderer = PostTests.renderer
    static let scene = ReferenceImageTests.scene

    /// A fresh, empty folder for one test.
    static func folder(_ name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "FoldscapeVideoRenderTests/\(name)")
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// One second, keys at 0 and 1 s (the camera turns), so frames differ. Made once: each key
    /// gets a new id when made, and the id is part of the timeline.
    static let timeline: Timeline = {
        var turned = scene
        turned.camera.yaw += 20
        var timeline = Timeline(length: 1)
        _ = timeline.addKey(scene, at: 0)
        _ = timeline.addKey(turned, at: 1)
        return timeline
    }()

    /// 4 frames a second, 48 × 32, 4 samples: four tiny frames.
    static var settings: VideoRenderSettings {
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

    @Test func framesAreEvenlySpacedAndStopBeforeTheEnd() {
        let frames = VideoFrames(frameRate: 30, length: 8, start: 0, end: 8)
        #expect(frames.range == 0..<240)
        #expect(frames.time(of: 0) == 0 && frames.time(of: 239) == 239.0 / 30)
    }

    @Test func aStretchKeepsTheTimelinesFrameNumbers() {
        #expect(VideoFrames(frameRate: 30, length: 8, start: 2, end: 4).range == 60..<120)
        #expect(VideoFrames(frameRate: 30, length: 8, start: 7, end: 20).range == 210..<240)
        // Start at or past the end still gives one frame.
        #expect(VideoFrames(frameRate: 30, length: 8, start: 8, end: 3).range == 239..<240)
        var settings = VideoRenderSettings()
        settings.start = 1
        #expect(settings.frames(length: 3).range == 30..<90)  // end nil: to the timeline's end
    }

    @Test func frameSizesAreEvenAndDraftsHalf() {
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

    @Test func theFolderRecognisesItsOwnVideo() throws {
        let url = try Self.folder("recognise")
        let folder = VideoFolder(url: url)
        let record = VideoFolder.Record(settings: Self.settings, pixelSize: SIMD2(48, 32))
        #expect(folder.contents(comparedWith: record, timeline: Self.timeline) == .empty)
        try folder.prepare(record: record, timeline: Self.timeline, scene: Self.scene)
        #expect(folder.contents(comparedWith: record, timeline: Self.timeline) == .sameVideo)
        var other = record
        other.samples = 8
        #expect(folder.contents(comparedWith: other, timeline: Self.timeline) == .otherVideo)
        var edited = Self.timeline
        edited.length = 2
        #expect(folder.contents(comparedWith: record, timeline: edited) == .otherVideo)
        // The timeline file is an ordinary scene file.
        #expect(try SceneFile.contents(from: Data(contentsOf: folder.sceneURL)).timeline == VideoFolder.asSaved(Self.timeline))
    }

    @Test func framesWithoutARecordAreAnotherVideo() throws {
        let url = try Self.folder("stray")
        try Data().write(to: url.appending(path: "frame_00000.png"))
        let record = VideoFolder.Record(settings: Self.settings, pixelSize: SIMD2(48, 32))
        #expect(VideoFolder(url: url).contents(comparedWith: record, timeline: Self.timeline) == .otherVideo)
    }

    // MARK: Rendering

    @Test func rendersEveryFrameAsAPNGWithItsScene() async throws {
        let url = try Self.folder("render")
        let video = Self.video(in: url)
        try await video.run(makeFrame: Self.makeFrame)
        #expect(video.framesDone == 4 && video.fractionDone == 1)
        for frame in 0..<4 {
            let file = VideoFolder(url: url).frameURL(frame)
            #expect(PixelImage(contentsOf: file) != nil)
            #expect(try SceneFile.scene(fromImageAt: file) == Self.timeline.scene(at: Double(frame) / 4))
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: url.path)
        #expect(!names.contains { $0.contains("partial") })
    }

    /// The same scene in two frames gets different noise, and the same frame always the same.
    @Test func noiseChangesEveryFrame() async throws {
        var still = Timeline(length: 1)
        _ = still.addKey(Self.scene, at: 0)
        let url = try Self.folder("noise")
        try await Self.video(still, in: url).run(makeFrame: Self.makeFrame)
        let folder = VideoFolder(url: url)
        let first = PixelImage(contentsOf: folder.frameURL(0))?.bytes
        let second = PixelImage(contentsOf: folder.frameURL(1))?.bytes
        #expect(first != nil && first != second)
    }

    /// A resumed video renders only the missing frames, and they come out identical.
    @Test func resumeGivesTheSameFrames() async throws {
        let url = try Self.folder("resume")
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

    @Test func stopFinishesTheFrameUnderWay() async throws {
        let url = try Self.folder("stop")
        let video = Self.video(in: url)
        var made = 0
        try await video.run(makeFrame: { scene, offset in
            made += 1
            if made == 2 { video.stop() }
            return Self.makeFrame(scene, offset)
        })
        #expect(video.framesDone == 2)
        #expect(VideoFolder(url: url).finishedFrames(in: 0..<4) == [0, 1])
    }

    /// Stop Now (cancel) keeps finished frames, leaves no partial file, and an old partial
    /// file from a crash is cleared on the next run.
    @Test func cancelKeepsFinishedFrames() async throws {
        let url = try Self.folder("cancel")
        let folder = VideoFolder(url: url)
        try Data().write(to: folder.partialURL(3))
        let video = Self.video(in: url)
        var made = 0
        let task = Task {
            try await video.run(makeFrame: { scene, offset in
                made += 1
                if made == 2 { withUnsafeCurrentTask { $0?.cancel() } }
                return Self.makeFrame(scene, offset)
            })
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(folder.finishedFrames(in: 0..<4) == [0])
        let names = try FileManager.default.contentsOfDirectory(atPath: url.path)
        #expect(!names.contains { $0.contains("partial") })
    }
}
