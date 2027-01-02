import Foundation
import simd
import Testing
@testable import Foldscape

/// The crossfader (step 12a): blending rules (`Blend`), the exact ends, saving beside the scene,
/// and the two tricks that keep a blend from jumping, checked on the GPU.
nonisolated struct MixerTests {
    static func mixer(towards scene: SceneModel, _ amount: Double) -> Mixer {
        Mixer(b: Mixer.Channel(name: "B", from: scene), amount: amount)
    }

    // MARK: The ends

    @Test(.tags(.model)) func emptyOrAtALeavesTheSceneAlone() throws {
        let scene = SceneModelTests.edited
        #expect(Mixer().applied(to: scene) == scene)
        #expect(Self.mixer(towards: try SceneModel.megastructureFixture(), 0).applied(to: scene) == scene)
        #expect(Self.mixer(towards: scene, 0).isMixing == false)
    }

    /// At 1 the shape and look are exactly B's; the view and its post stay A's.
    @Test(.tags(.model)) func atBTheShapeAndLookAreB() throws {
        let a = SceneModelTests.edited, b = try SceneModel.megastructureFixture()
        let mixed = Self.mixer(towards: b, 1).applied(to: a)
        #expect(mixed.fractal == b.fractal && mixed.material == b.material && mixed.lighting == b.lighting)
        #expect(mixed.camera == a.camera && mixed.lens == a.lens && mixed.post == a.post)

        // Direct `Fractal.blend` and `Mixer.Channel.blended` also preserve exact endpoints even
        // when plane counts, fold passes, or discrete fold switches differ between A and B.
        var richB = b.fractal
        richB.mengerFold = true
        richB.boxFold = true
        richB.sphereFold = true
        #expect(Fractal.blend(a.fractal, richB, 0) == a.fractal)
        #expect(Fractal.blend(a.fractal, richB, 1) == richB)
        let channel = Mixer.Channel(name: "B", from: b)
        #expect(channel.blended(into: a, 0) == a)
        #expect(channel.blended(into: a, 1) == channel.written(into: a))

        // Flat grounds (`ripples == 0` on both ends) blend stored ripple settings symmetrically.
        var flatA = Ground(isShown: true, ripples: 0, rippleSize: 1, ripplePattern: .waves)
        var flatB = Ground(isShown: true, ripples: 0, rippleSize: 4, ripplePattern: .choppy)
        let flatMid = Ground.blend(flatA, flatB, 0.5)
        let flatSwap = Ground.blend(flatB, flatA, 0.5)
        #expect(abs(flatMid.rippleSize - 2.0) < 1e-9)
        #expect(abs(flatSwap.rippleSize - 2.0) < 1e-9)
        flatA.isShown = false; flatB.isShown = true
        #expect(Ground.blend(flatA, flatB, 0) == flatA)
        #expect(Ground.blend(flatA, flatB, 1) == flatB)
    }

    // MARK: Rules

    @Test(.tags(.model)) func anglesGoTheShortWayRound() {
        #expect(abs(Blend.angle(170, -170, 0.5)) == 180)
        #expect(Blend.angle(10, 30, 0.5) == 20)
        #expect(abs(Blend.angle(-170, 170, 0.25) - -175) < 1e-12)
        #expect(abs(Blend.angle(170, -170, 0.75) - -175) < 1e-12)
    }

    @Test(.tags(.model)) func planeNormalsStayUnitLength() {
        let n = Blend.direction([1, 0, 0], [0, 1, 0], 0.5)
        #expect(abs(simd_length(n) - 1) < 1e-12)
        #expect(abs(n.x - n.y) < 1e-12)
        // Exactly opposite: no average, the nearer end.
        #expect(Blend.direction([1, 0, 0], [-1, 0, 0], 0.4) == [1, 0, 0])
    }

    /// Six planes towards three: every step has six, and each extra plane converges to its
    /// nearest plane in the shorter list (not blindly the last one).
    @Test(.tags(.model)) func fewerPlanesRepeatTheirLast() {
        let a = Fractal.reference
        var b = Fractal.reference
        b.planes = Array(FoldPlane.mengerStyle.prefix(3))
        let early = Fractal.blend(a, b, 0.01), late = Fractal.blend(a, b, 0.99)
        #expect(early.planes.count == 6 && late.planes.count == 6)
        // Diagonal planes [d,-d,0], [d,0,-d], [0,d,-d] pair with their nearest axis planes: +x, +x, +y.
        #expect(simd_distance(late.planes[3].normal, b.planes[0].normal) < 0.03)
        #expect(simd_distance(late.planes[4].normal, b.planes[0].normal) < 0.03)
        #expect(simd_distance(late.planes[5].normal, b.planes[1].normal) < 0.03)
        #expect(simd_distance(early.planes[4].normal, a.planes[4].normal) < 0.01)
    }

    /// Reordered planes match by nearest normal (not list index) and blend their offsets together,
    /// staying symmetric under Swap A and B (`blend(a, b, t) == blend(b, a, 1 − t)`).
    @Test(.tags(.model)) func planesMatchByNearestNormalAndBlendOffsets() {
        var a = Fractal.reference, b = Fractal.reference
        a.planes = [
            FoldPlane(normal: [1, 0, 0], offset: 0.2),
            FoldPlane(normal: [0, 1, 0], offset: -0.4),
            FoldPlane(normal: [0, 0, 1], offset: 0.6),
        ]
        // Same directions in reversed order, with different offsets.
        b.planes = [
            FoldPlane(normal: [0, 0, 1], offset: 0.0),
            FoldPlane(normal: [0, 1, 0], offset: 0.4),
            FoldPlane(normal: [1, 0, 0], offset: -0.2),
        ]
        let mid = Fractal.blend(a, b, 0.5)
        // Matched normals stay exact axis directions (no 90° twist from list-order mismatch),
        // and each offset blends to the midpoint of its matched pair.
        for plane in mid.planes {
            if simd_distance(plane.normal, [1, 0, 0]) < 1e-12 {
                #expect(abs(plane.offset - 0.0) < 1e-12)
            } else if simd_distance(plane.normal, [0, 1, 0]) < 1e-12 {
                #expect(abs(plane.offset - 0.0) < 1e-12)
            } else if simd_distance(plane.normal, [0, 0, 1]) < 1e-12 {
                #expect(abs(plane.offset - 0.3) < 1e-12)
            } else {
                Issue.record("Unexpected blended normal: \(plane.normal)")
            }
        }
        // Swap symmetry on equal-length reordered lists.
        let forward = Fractal.blend(a, b, 0.25)
        let backward = Fractal.blend(b, a, 0.75)
        for (p, q) in zip(forward.planes, backward.planes) {
            #expect(simd_distance(p.normal, q.normal) < 1e-12)
            #expect(abs(p.offset - q.offset) < 1e-12)
        }
    }

    /// Step 69b-2 (recommended, owner OK'd, 2026-12-25): two ends with as many planes each give the blend A's
    /// order up to halfway and B's from there, so neither end's order jumps as the mix leaves
    /// it. Before, one end's order held for the whole blend and the other end jumped.
    @Test(.tags(.model)) func equalCountsTakeTheNearerEndsPlaneOrder() {
        var a = Fractal.reference, b = Fractal.reference
        a.planes[0].offset = -0.3
        b.planes = a.planes
        b.movePlane(at: 0, by: 1)
        b.movePlane(at: 3, by: 1)
        // The same planes at both ends, so every blend is exactly one end's list.
        for (first, second) in [(a, b), (b, a)] {
            for t in [0.001, 0.25, 0.49] { #expect(Fractal.blend(first, second, t).planes == first.planes) }
            for t in [0.51, 0.75, 0.999] { #expect(Fractal.blend(first, second, t).planes == second.planes) }
        }
        // Exactly halfway neither end is nearer, and Swap A and B must keep the picture.
        #expect(Fractal.blend(a, b, 0.5).planes == Fractal.blend(b, a, 0.5).planes)
        // More planes at one end: the longer list's order throughout, as before.
        var longer = a
        longer.planes.append(FoldPlane.added)
        for t in [0.25, 0.75] {
            let mix = Fractal.blend(b, longer, t).planes
            #expect(mix.count == longer.planes.count)
            #expect(zip(mix, longer.planes).dropLast().allSatisfy { simd_distance($0.normal, $1.normal) < 1e-12 })
        }
    }

    /// Step 69b-2 (recommended, owner OK'd, 2026-12-25): Split After against Repeat all is one change of shape,
    /// not one per plane on the way. The end that splits keeps its number for the whole blend,
    /// as it does against an end with Mid-fold off; two ends that both split still step.
    @Test(.tags(.model)) func splitPlanesAgainstRepeatAllKeepsTheSplit() {
        var repeatAll = Fractal.reference, split = Fractal.reference
        repeatAll.foldsTwice = true
        split.foldsTwice = true
        split.midFoldSplit = 3
        for t in [0.001, 0.25, 0.5, 0.75, 0.999] {
            #expect(Fractal.blend(repeatAll, split, t).midFoldSplit == 3)
            #expect(Fractal.blend(split, repeatAll, t).midFoldSplit == 3)
        }
        var splitLater = split
        splitLater.midFoldSplit = 5
        #expect(Fractal.blend(split, splitLater, 0.5).midFoldSplit == 4)
        // Repeat all against Mid-fold off (whose stored number shows nowhere) stays Repeat all.
        var off = Fractal.reference
        off.midFoldSplit = 3
        #expect(Fractal.blend(repeatAll, off, 0.5).midFoldSplit == 0)
    }

    /// When both ends place their scaling centre inside their own folded wedge (e.g. Default
    /// Icosahedral → Sierpinski Octahedron), the blended centre stays inside the blended wedge,
    /// remains continuous near both ends, and stays symmetric under Swap A and B.
    @Test(.tags(.model)) func blendedCentreStaysInsideWedgeAndSwapsCleanly() throws {
        let a = Fractal(), b = try SceneModel.builtInPreset("Sierpinski Octahedron").fractal
        for amount in [0.001, 0.25, 0.5, 0.75, 0.999] {
            let mid = Fractal.blend(a, b, amount)
            for plane in mid.planes {
                #expect(simd_dot(mid.centre, plane.normal) - plane.offset >= -1e-6,
                        "centre \(mid.centre) fell behind plane \(plane) at \(amount)")
            }
            let swapped = Fractal.blend(b, a, 1 - amount)
            #expect(simd_distance(mid.centre, swapped.centre) < 1e-12)
        }
        #expect(simd_distance(Fractal.blend(a, b, 0.001).centre, a.centre) < 0.02)
        #expect(simd_distance(Fractal.blend(a, b, 0.999).centre, b.centre) < 0.02)
    }

    /// A Hybrid Schedule whose detail runs on the main planes has a centre of its own, which must
    /// stay inside the blended wedge too: with the schedule on at both ends, or at one.
    @Test(.tags(.model)) func blendedDetailCentreStaysInsideWedgeAndSwapsCleanly() throws {
        var a = Fractal(), b = try SceneModel.builtInPreset("Sierpinski Octahedron").fractal
        let plain = a
        a.schedule = IterationSchedule(isEnabled: true, fold: .same, scale: 2, centre: a.centre)
        b.schedule = IterationSchedule(isEnabled: true, fold: .same, scale: 2, centre: b.centre)
        for start in [a, plain] {
            for amount in [0.001, 0.25, 0.5, 0.75, 0.999] {
                let mid = Fractal.blend(start, b, amount)
                let depth = try #require(mid.planes.map { simd_dot(mid.schedule.centre, $0.normal) - $0.offset }.min())
                #expect(depth >= -1e-6, "detail centre \(mid.schedule.centre) is behind a plane at \(amount)")
                #expect(simd_distance(mid.schedule.centre, Fractal.blend(b, start, 1 - amount).schedule.centre) < 1e-12)
            }
            #expect(simd_distance(Fractal.blend(start, b, 0.001).schedule.centre, start.centre) < 0.02)
            #expect(simd_distance(Fractal.blend(start, b, 0.999).schedule.centre, b.schedule.centre) < 0.02)
        }
    }

    /// Morphing between built-in symmetries (default Icosahedral towards Octahedral presets,
    /// offset specimens, and Tetrahedral symmetry) stays solid at 50 % instead of vanishing into empty sky.
    @MainActor
    @Test(.tags(.gpu)) func morphBetweenSymmetriesStaysSolidAtHalf() throws {
        let base = SceneModel()
        var tetrahedral = base
        tetrahedral.fractal = tetrahedral.fractal.withSymmetry(.tetrahedral, centreAt: .vertex)
        let targets: [(String, SceneModel)] = [
            ("Sierpinski Octahedron", try SceneModel.builtInPreset("Sierpinski Octahedron")),
            ("Gossamer Cage", try SceneModel.builtInPreset("Gossamer Cage")),
            ("Shakudo Carapace", try SceneModel.builtInPreset("Shakudo Carapace")),
            ("Undertow", try SceneModel.builtInPreset("Undertow")),
            ("Verdigris", try SceneModel.builtInPreset("Verdigris")),
            ("Tetrahedral", tetrahedral),
        ]
        for (name, target) in targets {
            let mid = Self.mixer(towards: target, 0.5).applied(to: base)
            let image = Self.render(mid)
            // In the Normals debug view, sky pixels are pure black (0, 0, 0) and any hit has
            // encoded normal RGB > 0.
            let pixels = image.width * image.height
            var hits = 0
            for i in stride(from: 0, to: image.bytes.count, by: 4) {
                if image.bytes[i] > 0 || image.bytes[i + 1] > 0 || image.bytes[i + 2] > 0 { hits += 1 }
            }
            let coverage = Double(hits) / Double(pixels)
            #expect(coverage > 0.05, "\(name) at 50 % vanished (only \(Int(coverage * 100)) % hit pixels)")
        }
    }

    @Test(.tags(.model)) func switchesFollowTheRules() {
        var a = Fractal.reference, b = Fractal.reference
        a.iterations = 11; b.iterations = 4
        a.foldPasses = 1; b.foldPasses = 3
        b.foldsTwice = true; b.shiftBetweenFolds = [1, 0, 0]
        b.shape.kind = .ring
        let quarter = Fractal.blend(a, b, 0.25), threeQuarters = Fractal.blend(a, b, 0.75)
        #expect(quarter.iterations == 9 && threeQuarters.iterations == 6)  // 9.25, 5.75 rounded
        #expect(quarter.foldPasses == 3)
        #expect(quarter.foldsTwice && quarter.shiftBetweenFolds == [0.25, 0, 0])
        #expect(quarter.shape.kind == .box && threeQuarters.shape.kind == .box)
        #expect(quarter.shapeMorph == ShapeMorph(shape: b.shape, amount: 0.25))
    }

    /// An effect that is off at one end keeps the other end's settings for it whole through the
    /// blend: the off end's stored numbers show nowhere, so blending toward them would move a
    /// halo, a tint's angle, a bloom or a bokeh shape that only one scene has (outside review
    /// of 2026-12-30, #13 and T2 #6). On at both ends, or off at both, they blend as before.
    @Test(.tags(.model)) func settingsOfAnEffectOffAtOneEndStayTheOtherEndsOwn() {
        let yaws = (a: 0.0, b: 0.0, mix: 0.0)
        var sunOff = Lighting(), sunOn = Lighting()
        sunOff.sunIsOn = false; sunOff.haloStrength = 8; sunOff.haloSize = 40
        sunOn.haloStrength = 0; sunOn.haloSize = 10
        for (a, b) in [(sunOff, sunOn), (sunOn, sunOff)] {
            let mid = Lighting.blend(a, b, 0.5, cameraYaws: yaws)
            #expect(mid.haloStrength == 0 && mid.haloSize == 10)
        }
        var alsoOn = sunOn
        alsoOn.haloStrength = 4; alsoOn.haloSize = 30
        let bothOn = Lighting.blend(sunOn, alsoOn, 0.5, cameraYaws: yaws)
        #expect(bothOn.haloStrength == 2 && bothOn.haloSize == 20)

        var flat = Material(), tinted = Material()
        flat.slopeAmount = 0; flat.slopeAngle = 10; flat.top = [0, 0, 1]
        tinted.slopeAmount = 1; tinted.slopeAngle = 80; tinted.top = [1, 0, 0]
        for (a, b) in [(flat, tinted), (tinted, flat)] {
            let mid = Material.blend(a, b, 0.5)
            #expect(mid.slopeAmount == 0.5 && mid.slopeAngle == 80 && mid.top == [1, 0, 0])
        }
        var alsoTinted = tinted
        alsoTinted.slopeAngle = 40
        #expect(Material.blend(tinted, alsoTinted, 0.5).slopeAngle == 60)

        var noBloom = Post(), bloom = Post()
        noBloom.bloom = 0; noBloom.bloomThreshold = 8; noBloom.bloomRadius = 0
        bloom.bloom = 1; bloom.bloomThreshold = 2; bloom.bloomRadius = 1
        for (a, b) in [(noBloom, bloom), (bloom, noBloom)] {
            let mid = Post.blend(a, b, 0.5)
            #expect(mid.bloom == 0.5 && mid.bloomThreshold == 2 && mid.bloomRadius == 1)
        }
        var alsoBloom = bloom
        alsoBloom.bloomThreshold = 4
        #expect(Post.blend(bloom, alsoBloom, 0.5).bloomThreshold == 3)

        // A pinhole lens blurs nothing, so its blades and their turn are not seen.
        var pinhole = Lens(), open = Lens()
        pinhole.aperture = 0; pinhole.bokehBlades = 0; pinhole.bokehRotation = 0
        open.aperture = 0.1; open.bokehBlades = 6; open.bokehRotation = 90
        for (a, b, t) in [(pinhole, open, 0.25), (open, pinhole, 0.75)] {
            let mix = Lens.blend(a, b, t)
            #expect(mix.bokehBlades == 6 && mix.bokehRotation == 90)
        }
        var alsoOpen = open
        alsoOpen.bokehBlades = 8; alsoOpen.bokehRotation = 30
        let bothOpen = Lens.blend(open, alsoOpen, 0.5)
        #expect(bothOpen.bokehBlades == 7 && bothOpen.bokehRotation == 60)
    }

    /// Step 47a. The box fold is on as soon as either end has it, at that end's limit; the sphere
    /// fold grows from radii 0 at the end without it, which turns nothing inside out.
    @Test(.tags(.model)) func boxAndSphereFoldsFollowTheRules() {
        let a = Fractal.reference
        var b = Fractal.reference
        b.boxFold = true; b.boxFoldLimit = 1.5
        b.sphereFold = true; b.sphereInnerRadius = 0.4; b.sphereOuterRadius = 1.2
        let quarter = Fractal.blend(a, b, 0.25)
        #expect(quarter.boxFold && quarter.boxFoldLimit == 1.5)
        #expect(quarter.sphereFold)
        #expect(abs(quarter.sphereInnerRadius - 0.1) < 1e-12 && abs(quarter.sphereOuterRadius - 0.3) < 1e-12)
        // Neither end on: the stored values blend as they are, so Keep Mix keeps them.
        var c = Fractal.reference
        c.boxFoldLimit = 2; c.sphereOuterRadius = 3
        let half = Fractal.blend(a, c, 0.5)
        #expect(half.boxFold == false && half.sphereFold == false && half.boxFoldLimit == 1.5 && half.sphereOuterRadius == 2)
    }

    /// Main and detail iterations share one pair of sphere fold radii. With the fold in the main
    /// ones at one end and in the detail ones at the other, the radii blend and never reach 0, so
    /// neither stage's fold grows in from nothing: both are on all the way between.
    @Test(.tags(.model)) func sphereFoldInMainAtOneEndAndDetailAtTheOtherBlendsTheRadii() {
        var main = Fractal.reference, detail = Fractal.reference
        main.sphereFold = true; main.sphereInnerRadius = 0.4; main.sphereOuterRadius = 1.2
        detail.schedule.isEnabled = true; detail.schedule.sphereFold = true
        detail.sphereInnerRadius = 0.6; detail.sphereOuterRadius = 2
        for t in [0.001, 0.5, 0.999] {
            let mix = Fractal.blend(main, detail, t)
            #expect(mix.sphereFold && mix.schedule.isEnabled && mix.schedule.sphereFold)
            #expect(abs(mix.sphereInnerRadius - Blend.value(0.4, 0.6, t)) < 1e-12)
            #expect(abs(mix.sphereOuterRadius - Blend.value(1.2, 2, t)) < 1e-12)
        }
    }

    // MARK: Shape morph (step 12b)

    /// Different kinds morph from A's shape towards B's; the morph turns on the extended shader.
    @Test(.tags(.model)) func differentKindsMorph() {
        var b = Fractal.reference
        b.shape = BaseShape(kind: .ring, size: 1.2, thickness: 0.1)
        let mix = Fractal.blend(Fractal.reference, b, 0.3)
        #expect(mix.shape == Fractal.reference.shape)
        #expect(mix.shapeMorph == ShapeMorph(shape: b.shape, amount: 0.3))
        #expect(mix.usesExtendedStack && Fractal.reference.usesExtendedStack == false)
    }

    /// Swap A and B keeps the mixed scene (`EverySettingTests.swappingTheEndsKeepsTheMixedScene`)
    /// also in the values that show nowhere just then, which that test's two scenes don't reach:
    /// a fog or ground hidden at both ends.
    /// They used to stay A's, so Swap, then Show fog, gave a different fog than before the Swap,
    /// and a fog hugging a hidden ground (it reads the ground's height) held A's height until the
    /// mix reached B, then jumped.
    @Test(.tags(.model)) func swapKeepsTheStoredValuesOfPartsHiddenAtBothEnds() {
        var fogA = Fog(), fogB = Fog()
        fogA.hug = 0; fogB.hug = 2
        let cameras = (a: 1.0, b: 1.0, mix: 1.0)
        let fog = Fog.blend(fogA, fogB, 0.25, cameraDistances: cameras)
        let fogSwapped = Fog.blend(fogB, fogA, 0.75, cameraDistances: cameras)
        #expect(fog.isShown == false && abs(fog.hug - 0.5) < 1e-12 && abs(fogSwapped.hug - 0.5) < 1e-12)

        var groundA = Ground(), groundB = Ground()
        groundA.isShown = false; groundB.isShown = false
        groundA.height = -1; groundB.height = 1
        let ground = Ground.blend(groundA, groundB, 0.25), groundSwapped = Ground.blend(groundB, groundA, 0.75)
        #expect(ground.isShown == false && abs(ground.height + 0.5) < 1e-12 && abs(groundSwapped.height + 0.5) < 1e-12)
    }

    /// An end that already morphs (Keep Mix mid-morph) towards a shape it contains: still smooth.
    /// Box 60 % / ring 40 %, half-way to a bigger ring: box 30 %, the rings merged into 70 %.
    @Test(.tags(.model)) func keptMorphBlendsSmoothly() throws {
        var a = Fractal.reference, b = Fractal.reference
        let ring = BaseShape(kind: .ring, size: 1, thickness: 0.2)
        a.shapeMorph = ShapeMorph(shape: ring, amount: 0.4)
        b.shape = ring; b.shape.size = 1.7
        let mix = Fractal.blend(a, b, 0.5)
        #expect(mix.shape == a.shape)
        let morph = try #require(mix.shapeMorph)
        #expect(abs(morph.amount - 0.7) < 1e-12)
        #expect(abs(morph.shape.size - (0.2 * 1 + 0.5 * 1.7) / 0.7) < 1e-12)
        // The ends of the blend are the ends.
        #expect(Fractal.blend(a, b, 0).shape == a.shape && Fractal.blend(a, b, 0).shapeMorph == a.shapeMorph)
        #expect(Fractal.blend(a, b, 1).shape == b.shape && Fractal.blend(a, b, 1).shapeMorph == nil)
    }

    /// Three different kinds don't fit the shader's two slots: the two heaviest are kept, so the
    /// kept morph carries on unchanged as Mix leaves 0. Box 60 % / ring 40 % towards a slab:
    /// at 0.01 the slab (1 %) is dropped; at 0.3 the ring (28 %) is, box 42 % and slab 30 % kept.
    @Test(.tags(.model)) func threeKindsKeepTheHeaviestTwo() throws {
        var a = Fractal.reference, b = Fractal.reference
        let ring = BaseShape(kind: .ring)
        a.shapeMorph = ShapeMorph(shape: ring, amount: 0.4)
        b.shape.kind = .slab
        let early = Fractal.blend(a, b, 0.01)
        #expect(early.shape == a.shape && early.shapeMorph?.shape == ring)
        #expect(abs(try #require(early.shapeMorph).amount - 0.4) < 1e-12)
        let later = Fractal.blend(a, b, 0.3)
        #expect(later.shape == a.shape && later.shapeMorph?.shape == b.shape)
        #expect(abs(try #require(later.shapeMorph).amount - 0.3 / 0.72) < 1e-12)
    }

    /// Swap at exactly 50 % (a 12a known limit): ½ A + ½ B either way round, the same picture.
    @MainActor
    @Test(.tags(.gpu)) func swapAtHalfKeepsThePicture() throws {
        var a = try SceneModel.megastructureFixture()
        a.fractal.iterations = 2
        var b = a
        b.fractal.shape = BaseShape(kind: .ring, size: 0.875, thickness: 0.07)
        let forwards = Self.mixer(towards: b, 0.5).applied(to: a)
        let backwards = Self.mixer(towards: a, 0.5).applied(to: b)
        #expect(forwards.fractal.shape != backwards.fractal.shape)
        let comparison = ImageComparison(Self.render(forwards), Self.render(backwards))
        #expect(comparison.isWithinTolerance, "mean \(comparison.meanDifference), share \(comparison.noticeableShare)")
        // And it really differs from either end.
        #expect(ImageComparison(Self.render(forwards), Self.render(a)).isWithinTolerance == false)
    }

    /// Blends between the default scene and every preset stay inside what `clamped()` allows, so
    /// the renderer and the bounding ball are as safe as for any edited scene.
    @Test(.tags(.model)) func blendsStayInRange() throws {
        let a = SceneModel()
        for preset in PresetLibrary.standard.builtInPresets() {
            for amount in stride(from: 0.1, to: 1, by: 0.2) {
                let mixed = Self.mixer(towards: preset.scene, amount).applied(to: a)
                var clamped = mixed.clamped()
                // Rescaling unit normals can move the last bit; compare those with a tolerance.
                for (p, q) in zip(mixed.fractal.planes, clamped.fractal.planes) {
                    #expect(simd_distance(p.normal, q.normal) < 1e-12)
                    #expect(p.offset == q.offset)
                }
                clamped.fractal.planes = mixed.fractal.planes
                #expect(clamped == mixed, "\(preset.name) at \(amount)")
            }
        }
    }

    // MARK: Files

    @Test(.tags(.model)) func fileKeepsTheMixer() throws {
        let mixer = Self.mixer(towards: try SceneModel.builtInPreset("Brain Coral"), 0.4)
        let data = try SceneFile.data(for: SceneModelTests.edited, mixer: mixer)
        #expect(try SceneFile.contents(from: data) == SceneFile.Contents(scene: SceneModelTests.edited, mixer: mixer))
    }

    /// Single scenes (presets, rendered images, files without a mix) write no mixer: they read
    /// exactly as before, in this Foldscape and older ones.
    @Test(.tags(.model)) func emptyMixerIsNotWritten() throws {
        let json = String(decoding: try SceneFile.data(for: SceneModel()), as: UTF8.self)
        #expect(json.contains("mixer") == false)
        let old = #"{ "format": "foldscape-scene", "version": 1, "scene": { } }"#
        #expect(try SceneFile.contents(from: Data(old.utf8)).mixer == Mixer())
    }

    @Test(.tags(.model)) func badMixerIsClampedOnLoad() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { },"# +
            #" "mixer": { "amount": 7, "b": { "name": "X", "fractal": { "scale": 9 } } } }"#
        let mixer = try SceneFile.contents(from: Data(json.utf8)).mixer
        #expect(mixer.amount == 1)
        #expect(mixer.b?.fractal.scale == Fractal.scaleRange.upperBound)
        #expect(mixer.b?.material == Material() && mixer.b?.lighting == Lighting())
    }

    @Test(.tags(.model)) func damagedMixerKeepsTheScene() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5 } },"# +
            #" "mixer": { "amount": "half" } }"#
        let contents = try SceneFile.contents(from: Data(json.utf8))
        #expect(contents.scene.fractal.scale == 2.5 && contents.mixer == Mixer())
    }

    /// Neither end folds twice: the hidden shifts survive a blend (and so Keep Mix).
    @Test(.tags(.model)) func unusedShiftBetweenFoldsIsKept() {
        var a = Fractal.reference
        a.shiftBetweenFolds = [1, 0, 0]
        #expect(Fractal.blend(a, Fractal.reference, 0.25).shiftBetweenFolds == [0.75, 0, 0])
    }

    // MARK: Same picture (GPU)

    /// The plane-count trick: repeating the last plane draws the same shape (`Fractal.blend`).
    @MainActor
    @Test(.tags(.gpu)) func repeatedLastPlaneDrawsTheSamePicture() throws {
        var scene = try SceneModel.builtInPreset("Brain Coral")
        let before = Self.render(scene)
        let planes = scene.fractal.planes
        let lastPlane = try #require(planes.last)
        scene.fractal.planes = planes + Array(repeating: lastPlane, count: 6 - planes.count)
        let comparison = ImageComparison(Self.render(scene), before)
        #expect(comparison.isWithinTolerance, "mean \(comparison.meanDifference), share \(comparison.noticeableShare)")
    }

    /// The Fold twice trick: folding twice with no shift draws the same shape for a symmetry's
    /// planes (here the octahedral group's, sorted in one pass), though through the extended pipeline.
    @MainActor
    @Test(.tags(.gpu)) func foldingTwiceWithoutShiftDrawsTheSamePicture() throws {
        var scene = try SceneModel.builtInPreset("Sierpinski Octahedron")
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
