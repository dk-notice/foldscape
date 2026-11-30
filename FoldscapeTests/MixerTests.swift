import Foundation
import simd
import Testing
@testable import Foldscape

/// The crossfader (step 12a): blending rules (`Blend`), the exact ends, saving beside the scene,
/// and the two tricks that keep a blend from jumping, checked on the GPU.
struct MixerTests {
    static func preset(_ name: String) throws -> SceneModel {
        try #require(PresetLibrary.standard.builtInPresets().first { $0.name == name }).scene
    }

    static func mixer(towards scene: SceneModel, _ amount: Double) -> Mixer {
        Mixer(b: Mixer.Channel(name: "B", from: scene), amount: amount)
    }

    // MARK: The ends

    @Test func emptyOrAtALeavesTheSceneAlone() throws {
        let scene = SceneModelTests.edited
        #expect(Mixer().applied(to: scene) == scene)
        #expect(Self.mixer(towards: try Self.preset("Megastructure"), 0).applied(to: scene) == scene)
        #expect(!Self.mixer(towards: scene, 0).isMixing)
    }

    /// At 1 the shape and look are exactly B's; the view and its post stay A's.
    @Test func atBTheShapeAndLookAreB() throws {
        let a = SceneModelTests.edited, b = try Self.preset("Megastructure")
        let mixed = Self.mixer(towards: b, 1).applied(to: a)
        #expect(mixed.fractal == b.fractal && mixed.material == b.material && mixed.lighting == b.lighting)
        #expect(mixed.camera == a.camera && mixed.lens == a.lens && mixed.post == a.post)
    }

    // MARK: Rules

    @Test func anglesGoTheShortWayRound() {
        #expect(abs(Blend.angle(170, -170, 0.5)) == 180)
        #expect(Blend.angle(10, 30, 0.5) == 20)
        #expect(abs(Blend.angle(-170, 170, 0.25) - -175) < 1e-12)
        #expect(abs(Blend.angle(170, -170, 0.75) - -175) < 1e-12)
    }

    @Test func planeNormalsStayUnitLength() {
        let n = Blend.direction([1, 0, 0], [0, 1, 0], 0.5)
        #expect(abs(simd_length(n) - 1) < 1e-12)
        #expect(abs(n.x - n.y) < 1e-12)
        // Exactly opposite: no average, the nearer end.
        #expect(Blend.direction([1, 0, 0], [-1, 0, 0], 0.4) == [1, 0, 0])
    }

    /// Six planes towards three: the three gain copies of their last plane, so every step has six.
    @Test func fewerPlanesRepeatTheirLast() {
        let a = Fractal()
        var b = Fractal()
        b.planes = Array(FoldPlane.mengerStyle.prefix(3))
        let early = Fractal.blend(a, b, 0.01), late = Fractal.blend(a, b, 0.99)
        #expect(early.planes.count == 6 && late.planes.count == 6)
        for i in 3..<6 {
            #expect(simd_distance(late.planes[i].normal, b.planes[2].normal) < 0.03)
        }
        #expect(simd_distance(early.planes[4].normal, a.planes[4].normal) < 0.01)
    }

    @Test func switchesFollowTheRules() {
        var a = Fractal(), b = Fractal()
        a.iterations = 11; b.iterations = 4
        a.foldPasses = 1; b.foldPasses = 3
        b.foldsTwice = true; b.shiftBetweenFolds = [1, 0, 0]
        b.shape.kind = .ring
        let quarter = Fractal.blend(a, b, 0.25), threeQuarters = Fractal.blend(a, b, 0.75)
        #expect(quarter.iterations == 9 && threeQuarters.iterations == 6)  // 9.25, 5.75 rounded
        #expect(quarter.foldPasses == 3)
        #expect(quarter.foldsTwice && quarter.shiftBetweenFolds == [0.25, 0, 0])
        #expect(quarter.shape.kind == .box && threeQuarters.shape.kind == .ring)
    }

    /// Blends between the default scene and every preset stay inside what `clamped()` allows, so
    /// the renderer and the bounding ball are as safe as for any edited scene.
    @Test func blendsStayInRange() throws {
        let a = SceneModel()
        for preset in PresetLibrary.standard.builtInPresets() {
            for amount in stride(from: 0.1, to: 1, by: 0.2) {
                let mixed = Self.mixer(towards: preset.scene, amount).applied(to: a)
                var clamped = mixed.clamped()
                // Rescaling unit normals can move the last bit; compare those with a tolerance.
                for (p, q) in zip(mixed.fractal.planes, clamped.fractal.planes) {
                    #expect(simd_distance(p.normal, q.normal) < 1e-12)
                }
                clamped.fractal.planes = mixed.fractal.planes
                #expect(clamped == mixed, "\(preset.name) at \(amount)")
            }
        }
    }

    // MARK: Files

    @Test func fileKeepsTheMixer() throws {
        let mixer = Self.mixer(towards: try Self.preset("Coral"), 0.4)
        let data = try SceneFile.data(for: SceneModelTests.edited, mixer: mixer)
        #expect(try SceneFile.contents(from: data) == SceneFile.Contents(scene: SceneModelTests.edited, mixer: mixer))
    }

    /// Single scenes (presets, rendered images, files without a mix) write no mixer: they read
    /// exactly as before, in this Foldscape and older ones.
    @Test func emptyMixerIsNotWritten() throws {
        let json = String(decoding: try SceneFile.data(for: SceneModel()), as: UTF8.self)
        #expect(!json.contains("mixer"))
        let old = #"{ "format": "foldscape-scene", "version": 1, "scene": { } }"#
        #expect(try SceneFile.contents(from: Data(old.utf8)).mixer == Mixer())
    }

    @Test func badMixerIsClampedOnLoad() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { },"# +
            #" "mixer": { "amount": 7, "b": { "name": "X", "fractal": { "scale": 9 } } } }"#
        let mixer = try SceneFile.contents(from: Data(json.utf8)).mixer
        #expect(mixer.amount == 1)
        #expect(mixer.b?.fractal.scale == Fractal.scaleRange.upperBound)
        #expect(mixer.b?.material == Material())
    }

    @Test func damagedMixerKeepsTheScene() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5 } },"# +
            #" "mixer": { "amount": "half" } }"#
        let contents = try SceneFile.contents(from: Data(json.utf8))
        #expect(contents.scene.fractal.scale == 2.5 && contents.mixer == Mixer())
    }

    /// Neither end folds twice: the hidden shifts survive a blend (and so Keep Mix).
    @Test func unusedShiftBetweenFoldsIsKept() {
        var a = Fractal()
        a.shiftBetweenFolds = [1, 0, 0]
        #expect(Fractal.blend(a, Fractal(), 0.25).shiftBetweenFolds == [0.75, 0, 0])
    }

    // MARK: Same picture (GPU)

    /// The plane-count trick: repeating the last plane draws the same shape (`Fractal.blend`).
    @MainActor
    @Test func repeatedLastPlaneDrawsTheSamePicture() throws {
        var scene = try Self.preset("Sierpinski Tetrahedron")
        let before = Self.render(scene)
        let planes = scene.fractal.planes
        scene.fractal.planes = planes + Array(repeating: planes.last!, count: 6 - planes.count)
        let comparison = ImageComparison(Self.render(scene), before)
        #expect(comparison.isWithinTolerance, "mean \(comparison.meanDifference), share \(comparison.noticeableShare)")
    }

    /// The Fold twice trick: folding twice with no shift draws the same shape for a symmetry's
    /// planes (here the octahedral group's, sorted in one pass), though through the extended pipeline.
    @MainActor
    @Test func foldingTwiceWithoutShiftDrawsTheSamePicture() throws {
        var scene = try Self.preset("Sierpinski Octahedron")
        let before = Self.render(scene)
        scene.fractal.foldsTwice = true
        scene.fractal.shiftBetweenFolds = .zero
        let comparison = ImageComparison(Self.render(scene), before)
        #expect(comparison.isWithinTolerance, "mean \(comparison.meanDifference), share \(comparison.noticeableShare)")
    }

    @MainActor static func render(_ scene: SceneModel) -> PixelImage {
        PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(width: 200, height: 150, scene: scene,
                                                                         debugView: .normals))
    }
}
