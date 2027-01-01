import Foundation
import Testing
@testable import Foldscape

/// The mixer's weight per track (step 39): B's colors with A's shape, a track held at A, a
/// weight as a share of the amount, and saving. Swap with weights keeping the picture is
/// `EverySettingTests.swappingWithWeightsKeepsTheMixedScene`.
@Suite(.tags(.model))
nonisolated struct MixerWeightTests {
    static let a = EverySettingTests.other
    static let b = EverySettingTests.blendEnd

    static func mixer(_ amount: Double, _ weigh: (inout Mixer.Weights) -> Void) -> Mixer {
        var mixer = Mixer(b: .init(name: "B", from: b), amount: amount)
        weigh(&mixer.weights)
        return mixer
    }

    /// The weights' tracks hold exactly the parts end B carries, so a track's weight reaches
    /// every setting B brings and nothing else.
    @Test func theChannelIsItsTracks() {
        let endB = Mixer.Channel(name: "B", from: Self.b).written(into: Self.a)
        var copied = Self.a
        for track in Mixer.Channel.tracks { track.copy(from: endB, into: &copied) }
        #expect(copied == endB)
    }

    /// The halo is the sun's, but its settings are the Sky track's. With Lights and Sky at
    /// one share it keeps the lit end's halo (`MixerTests`). With Lights held back, A's sun stays
    /// lit all the way, so the halo glides to B's own and lands on it without a step, though
    /// B's sun is off.
    @Test func theHaloGlidesToBsWhenTheLightsAreHeldBack() {
        var a = Self.a, b = Self.b
        a.lighting.sunIsOn = true; a.lighting.haloStrength = 1
        b.lighting.sunIsOn = false; b.lighting.haloStrength = 8
        func halo(_ amount: Double, lights: Double) -> Double {
            var mixer = Mixer(b: .init(name: "B", from: b), amount: amount)
            mixer.weights.lights = lights
            return mixer.applied(to: a).lighting.haloStrength
        }
        #expect(halo(0.5, lights: 1) == 1)
        #expect(halo(0.5, lights: 0) == 4.5)
        #expect(abs(halo(0.999, lights: 0) - 8) < 0.01 && halo(1, lights: 0) == 8)
        #expect(abs(halo(0.999, lights: 0.5) - 8) < 0.01)
    }

    /// The step's goal: a mix that takes B's colors (and light) with A's shape.
    @Test func bsColorsWithAsShape() {
        let mixed = Self.mixer(1) { $0.shape = 0 }.applied(to: Self.a)
        #expect(mixed.fractal == Self.a.fractal)
        #expect(mixed.material == Self.b.material && mixed.lighting == Self.b.lighting && mixed.ground == Self.b.ground)
        #expect(mixed.camera == Self.a.camera && mixed.placement == Self.a.placement)
    }

    /// Each track at weight 0 keeps every one of its settings A's while the others mix as they
    /// would with every weight at 1.
    @Test(arguments: Mixer.Channel.tracks)
    func aTrackAtZeroStaysA(track: Track.Name) {
        var mixer = Self.mixer(0.6) { _ in }
        let full = mixer.applied(to: Self.a)
        mixer.weights[track] = 0
        let mixed = mixer.applied(to: Self.a)
        for setting in TrackSetting.all {
            let expected = setting.track == track ? Self.a : full
            #expect(setting.isEqual(mixed, expected), "\(setting.name) with \(track) at 0")
        }
    }

    /// A weight scales the amount: Shape at 0.5 with the mix at 80 % is the shape 40 % of the way.
    @Test func aWeightIsAShareOfTheAmount() {
        let mixed = Self.mixer(0.8) { $0.shape = 0.5 }.applied(to: Self.a)
        #expect(mixed.fractal == Fractal.blend(Self.a.fractal, Self.b.fractal, 0.4))
        #expect(mixed.material == Material.blend(Self.a.material, Self.b.material, 0.8))
    }

    @Test func everyWeightAtZeroIsNotMixing() {
        let mixer = Self.mixer(0.7) { $0 = Mixer.Weights(); $0.shape = 0; $0.surface = 0; $0.lights = 0; $0.sky = 0 }
        #expect(mixer.isMixing == false)
        #expect(mixer.applied(to: Self.a) == Self.a)
    }

    /// Weights all at 1 change nothing (the step-12 path); Swap gives back weights of exactly 1.
    @Test func fullWeightsMixAsBefore() throws {
        let mixer = Self.mixer(0.3) { _ in }
        #expect(mixer.applied(to: Self.a) == Mixer.Channel(name: "B", from: Self.b).blended(into: Self.a, 0.3))
        let swapped = try #require(mixer.swapped(with: Self.a)).mixer
        #expect(swapped.weights.areFull && swapped.amount == 1 - 0.3)
    }

    /// A track at weight 0 isn't swapped: A keeps its parts and B its own, so raising the
    /// weight after a Swap still mixes towards B's (here Shape: B's fractal stays in B).
    @Test func swapKeepsBsPartsForATrackAtZero() throws {
        let mixer = Self.mixer(0.6) { $0.shape = 0 }
        let (edited, swapped) = try #require(mixer.swapped(with: Self.a))
        #expect(edited.fractal == Self.a.fractal && edited.material == Self.b.material)
        #expect(swapped.b?.fractal == Self.b.fractal && swapped.b?.material == Self.a.material)
    }

    /// With every weight at 0 there is nothing to swap.
    @Test func everyWeightAtZeroCantSwap() {
        let mixer = Self.mixer(0.6) { $0.shape = 0; $0.surface = 0; $0.lights = 0; $0.sky = 0 }
        #expect(mixer.canSwap == false && mixer.swapped(with: Self.a) == nil)
    }

    // MARK: Files

    @Test func fileKeepsTheWeights() throws {
        let mixer = Self.mixer(0.4) { $0.surface = 0; $0.sky = 0.25 }
        let contents = try SceneFile.contents(from: SceneFile.data(for: Self.a, mixer: mixer))
        #expect(contents.mixer == mixer)
    }

    /// Weights all at 1 aren't written, so a file without per-track weights is as before.
    @Test func fullWeightsAreNotWritten() throws {
        let json = String(decoding: try SceneFile.data(for: Self.a, mixer: Self.mixer(0.4) { _ in }), as: UTF8.self)
        #expect(json.contains("weights") == false)
    }

    /// Out of range is clamped; a missing weight is 1.
    @Test func badWeightsAreClampedOnLoad() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { },"# +
            #" "mixer": { "amount": 0.5, "b": { "name": "X" }, "weights": { "shape": -2, "sky": 3 } } }"#
        let weights = try SceneFile.contents(from: Data(json.utf8)).mixer.weights
        #expect(weights.shape == 0 && weights.sky == 1 && weights.surface == 1 && weights.lights == 1)
    }

    // MARK: Undo

    @Test @MainActor func aWeightChangeIsOneUndoStep() {
        let (state, undoManager) = AppState.forTestsWithUndo()
        undoManager.asOneEvent { state.fillMixerB(named: "B", from: Self.b, actionName: "Fill B") }
        let before = state.mixer
        var mixer = before
        mixer.weights.surface = 0.5
        undoManager.asOneEvent { state.setMixer(mixer, actionName: "Change Surface Weight") }
        #expect(state.mixer.weights.surface == 0.5)
        undoManager.undo()
        #expect(state.mixer == before)
    }
}
