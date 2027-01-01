import Testing
@testable import Foldscape

/// The rules of a safe mutation (`MutationSearch`) with the probe pictures answered here, so
/// each branch is reached on purpose: which candidate is tried next, when the camera is backed
/// out or the shape reframed, and that a search with nothing usable gives nil instead of a dead
/// scene. No GPU: `MutationTests` runs the same searches with the renderer's real probes.
@Suite(.tags(.model))
@MainActor
struct MutationSearchTests {
    static let base = SceneModel()
    static let seed: UInt64 = 7

    /// Probes that answer every shape candidate with `state`, and count what was asked.
    final class Asked {
        var states: [(scene: SceneModel, minHits: Int)] = []
        var getOuts = 0
        var frames = 0
    }

    static func probes(_ asked: Asked, getOut: OrbitCamera? = nil, frameShape: OrbitCamera? = nil,
                       state: @escaping (SceneModel) -> MutationSearch.ShapeCandidateState) -> MutationSearch.ShapeProbes {
        MutationSearch.ShapeProbes(
            state: { scene, minHits in
                asked.states.append((scene, minHits))
                return state(scene)
            },
            getOut: { _ in
                asked.getOuts += 1
                return getOut
            },
            frameShape: { _ in
                asked.frames += 1
                return frameShape
            })
    }

    static func candidate(_ strength: Mutation.Strength, attempt: Int, seed: UInt64 = seed) -> SceneModel {
        Mutation.apply(.shape, strength: strength, to: base, seed: Mutation.retrySeed(for: seed, attempt: attempt))
    }

    // MARK: Shape

    @Test func theFirstUsableCandidateIsReturnedAndNoMoreAreTried() async {
        let asked = Asked()
        let third = Self.candidate(.wild, attempt: 2)
        let found = await MutationSearch.shape(
            of: Self.base, strength: .wild, seed: Self.seed, minHits: 9, display: { $0 },
            probes: Self.probes(asked) { $0 == third ? .usable : .notVisible })
        #expect(found == third)
        #expect(asked.states.count == 3 && asked.states.allSatisfy { $0.minHits == 9 })
        #expect(asked.getOuts == 0 && asked.frames == 0)
    }

    /// Ten seeds at the strength asked, then six gentle ones; a gentle search has no second wave.
    @Test func afterTenSeedsItTriesSixGentleOnes() async {
        let asked = Asked()
        let firstGentle = Self.candidate(.gentle, attempt: 10)
        let found = await MutationSearch.shape(
            of: Self.base, strength: .wild, seed: Self.seed, minHits: 4, display: { $0 },
            probes: Self.probes(asked) { $0 == firstGentle ? .usable : .notVisible })
        #expect(found == firstGentle)
        #expect(asked.states.count == 11)

        let gentleAsked = Asked()
        let none = await MutationSearch.shape(
            of: Self.base, strength: .gentle, seed: Self.seed, minHits: 4, display: { $0 },
            probes: Self.probes(gentleAsked) { _ in .notVisible })
        #expect(none == nil)
        // The ten candidates, and nothing to reframe with: `frameShape` gave no camera.
        #expect(gentleAsked.states.count == 10 && gentleAsked.frames == 1)
    }

    /// Nothing usable and no way to frame the shape: nil, never the unusable candidate.
    @Test func aShapeThatIsNeverVisibleGivesNil() async {
        let asked = Asked()
        let found = await MutationSearch.shape(
            of: Self.base, strength: .wild, seed: Self.seed, minHits: 4, display: { $0 },
            probes: Self.probes(asked) { _ in .notVisible })
        #expect(found == nil)
        #expect(asked.states.count == 16)
        // The first candidate and the first gentle one are each offered for reframing.
        #expect(asked.frames == 2 && asked.getOuts == 0)
    }

    /// A candidate that encloses the camera is kept with the camera backed out, once a second
    /// probe (four hits, the recovery's own number) says that view is usable.
    @Test func aCandidateEnclosingTheCameraIsBackedOutAndProbedAgain() async {
        let asked = Asked()
        var out = Self.base.camera
        out.distance *= 3
        let found = await MutationSearch.shape(
            of: Self.base, strength: .wild, seed: Self.seed, minHits: 9, display: { $0 },
            probes: Self.probes(asked, getOut: out) { $0.camera == out ? .usable : .cameraInside })
        var expected = Self.candidate(.wild, attempt: 0)
        expected.camera = out
        #expect(found == expected, "the first candidate that enclosed the camera, seen from outside")
        #expect(asked.states.count == 17 && asked.states.last?.minHits == 4)
        #expect(asked.getOuts == 1 && asked.frames == 0)
    }

    /// Backed out but still not usable: the shape is framed instead, and that view probed too.
    @Test func aBackedOutViewThatFailsIsReframed() async {
        let asked = Asked()
        var out = Self.base.camera, framed = Self.base.camera
        out.distance *= 3
        framed.distance *= 5
        let found = await MutationSearch.shape(
            of: Self.base, strength: .wild, seed: Self.seed, minHits: 9, display: { $0 },
            probes: Self.probes(asked, getOut: out, frameShape: framed) { $0.camera == framed ? .usable : .cameraInside })
        var expected = Self.candidate(.wild, attempt: 0)
        expected.camera = framed
        #expect(found == expected)
        #expect(asked.getOuts == 1 && asked.frames == 1)
    }

    /// Every fallback view is probed before it is returned: one that fails too gives nil, not
    /// the user stranded inside the solid.
    @Test func fallbackViewsThatFailTheirProbeGiveNil() async {
        let asked = Asked()
        var out = Self.base.camera, framed = Self.base.camera
        out.distance *= 3
        framed.distance *= 5
        let found = await MutationSearch.shape(
            of: Self.base, strength: .wild, seed: Self.seed, minHits: 9, display: { $0 },
            probes: Self.probes(asked, getOut: out, frameShape: framed) { _ in .cameraInside })
        #expect(found == nil)
        // The first candidate is backed out, then framed; the first gentle one is framed.
        #expect(asked.getOuts == 1 && asked.frames == 2)
        #expect(asked.states.count == 16 + 3)
    }

    /// A slot with nothing usable stays empty after its eight gentle rescue seeds: never a copy
    /// of the scene it started from, and never another slot's.
    @Test func variationsLeaveASlotWithNothingUsableEmpty() async throws {
        let asked = Asked()
        let rescue = Mutation.apply(.shape, strength: .gentle, to: Self.base, seed: Mutation.retrySeed(
            for: Mutation.variationSeed(baseSeed: Self.seed, slot: 1), attempt: 22))
        let found = try #require(await MutationSearch.shapeVariations(
            of: Self.base, strength: .wild, baseSeed: Self.seed, count: 3, minHits: 9, display: { $0 },
            probes: Self.probes(asked) { $0 == rescue ? .usable : .notVisible }))
        #expect(found == [nil, rescue, nil])
        // Per slot 16 seeds and 8 rescue seeds, but slot 1's rescue stops at its third.
        #expect(asked.states.count == 24 + 19 + 24)
        #expect(asked.states.filter { $0.minHits == 4 }.count == 8 + 3 + 8, "a rescue asks for at most four hits")
    }

    // MARK: Look

    static let floor = MutationSearch.BrightnessFloor(minLitPixels: 4, minMeanLuma: 0.01)
    static let lit = MutationSearch.ShadedBrightness(litPixels: 100, meanLuma: 0.3)
    static let black = MutationSearch.ShadedBrightness(litPixels: 0, meanLuma: 0)

    @Test func withNoFloorALookIsReturnedUnprobed() async {
        var probed = 0, prepared = 0
        let found = await MutationSearch.look(
            .light, of: Self.base, strength: .wild, seed: Self.seed, brightnessFloor: .none, display: { $0 },
            prepare: { prepared += 1 }, brightness: { _ in probed += 1; return Self.black })
        #expect(found == Mutation.apply(.light, strength: .wild, to: Self.base, seed: Self.seed))
        #expect(probed == 0 && prepared == 0)
    }

    /// Eight seeds at the strength asked, then four gentle ones; a picture that can't be made
    /// (nil) counts as failed. Nil when none keeps the floor.
    @Test func aLookThatAlwaysGoesBlackGivesNil() async {
        var probed = 0, prepared = 0
        let found = await MutationSearch.look(
            .light, of: Self.base, strength: .wild, seed: Self.seed, brightnessFloor: Self.floor, display: { $0 },
            prepare: { prepared += 1 }, brightness: { _ in probed += 1; return probed.isMultiple(of: 2) ? nil : Self.black })
        #expect(found == nil)
        #expect(probed == 12 && prepared == 1)

        var gentleProbed = 0
        let gentle = await MutationSearch.look(
            .light, of: Self.base, strength: .gentle, seed: Self.seed, brightnessFloor: Self.floor, display: { $0 },
            prepare: {}, brightness: { _ in gentleProbed += 1; return Self.black })
        #expect(gentle == nil && gentleProbed == 8)
    }

    @Test func theFirstLookThatKeepsTheFloorIsReturned() async {
        let tenth = Mutation.apply(.surface, strength: .gentle, to: Self.base, seed: Mutation.retrySeed(for: Self.seed, attempt: 9))
        var probed = 0
        let found = await MutationSearch.look(
            .surface, of: Self.base, strength: .wild, seed: Self.seed, brightnessFloor: Self.floor, display: { $0 },
            prepare: {}, brightness: { scene in probed += 1; return scene == tenth ? Self.lit : Self.black })
        #expect(found == tenth, "the second gentle seed, after the eight at the strength asked")
        #expect(probed == 10)
    }

    @Test func lookVariationsKeepAFailedSlotEmpty() async throws {
        var seeds: [UInt64] = []
        let found = try #require(await MutationSearch.lookVariations(baseSeed: Self.seed, count: 4) { slotSeed in
            seeds.append(slotSeed)
            return seeds.count.isMultiple(of: 2) ? nil : Self.base
        })
        #expect(found == [Self.base, nil, Self.base, nil])
        #expect(seeds == (0..<4).map { Mutation.variationSeed(baseSeed: Self.seed, slot: $0) })
    }
}
