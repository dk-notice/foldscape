import Foundation
import simd
import Testing
@testable import Foldscape

/// The Material Mask's rules as plain data (step 70e-1): the band's shape, how a scene saved
/// with material drivers opens, and how two masks blend.
@Suite(.tags(.model))
nonisolated struct MaterialMaskTests {
    /// What `sampleMaterialDriver()` (`PathTracer.h`) gives a driver's ramp at `value`, 0…1.
    private static func rampWeight(_ value: Double, min rangeMin: Double, max rangeMax: Double) -> Double {
        let span = rangeMax - rangeMin
        if abs(span) < 1e-4 { return value >= rangeMin ? 1 : 0 }
        return ((value - rangeMin) / span).clamped(to: 0...1)
    }

    private static func decoded(_ json: String) throws -> Material {
        try JSONDecoder().decode(Material.self, from: Data(json.utf8))
    }

    /// All accent inside the band, none outside, and a straight fade in from each edge.
    @Test func theBandIsFullInsideAndFadesInFromBothEdges() {
        var mask = MaterialMask()
        mask.source = .curvature
        (mask.position, mask.width, mask.feather) = (0.5, 0.4, 0.1)
        #expect(mask.weight(at: 0.29) == 0 && mask.weight(at: 0.71) == 0)
        #expect(mask.weight(at: 0.41) == 1 && mask.weight(at: 0.5) == 1 && mask.weight(at: 0.59) == 1)
        #expect(abs(mask.weight(at: 0.35) - 0.5) < 1e-9 && abs(mask.weight(at: 0.65) - 0.5) < 1e-9)
        mask.feather = 0
        #expect(mask.weight(at: 0.31) == 1 && mask.weight(at: 0.29) == 0 && mask.weight(at: 0.71) == 0,
                "no feather: a sharp edge")
    }

    /// The promise behind opening old scenes: for every kind of driver ramp (rising, falling,
    /// a hard step, ends outside 0…1), the band made from it weighs every value the pattern
    /// can take exactly as the ramp did.
    @Test func aDriversRampBecomesABandWithTheSameWeights() {
        let ramps: [(Double, Double)] = [(0.2, 0.8), (0.8, 0.2), (0.20, 0.04), (0.35, 0.78), (0.5, 0.5),
                                         (-0.5, 0.5), (0.5, 1.5), (1.5, 0.5), (0.3, -0.4), (-2, 4), (4, -2)]
        var worst = 0.0, worstCase = ""
        for source in Material.GradientSource.allCases {
            // Where each pattern's values can lie (`MaterialMask.band`).
            let endsAtOne: Set<Material.GradientSource> = [.crease, .curvature, .rim, .veining]
            let lowest = source == .strata ? -2.0 : 0.0, highest = endsAtOne.contains(source) ? 1.0 : 4.0
            for (rangeMin, rangeMax) in ramps {
                var mask = MaterialMask()
                (mask.position, mask.width, mask.feather) = MaterialMask.band(source: source, rangeMin: rangeMin, rangeMax: rangeMax)
                #expect(mask.clamped() == mask, "the band fits the mask's ranges: \(source) \(rangeMin)…\(rangeMax)")
                for step in 0...600 {
                    let value = lowest + (highest - lowest) * Double(step) / 600
                    let difference = abs(mask.weight(at: value) - Self.rampWeight(value, min: rangeMin, max: rangeMax))
                    if difference > worst { (worst, worstCase) = (difference, "\(source) \(rangeMin)…\(rangeMax) at \(value)") }
                }
            }
        }
        #expect(worst < 1e-9, "a band weighs differently from its driver: \(worstCase)")
    }

    /// A scene saved before the mask: drivers that share a pattern and range open as one mask
    /// (Low the base value, High the accent's), one that disagrees keeps a pattern of its own,
    /// and a value without a driver is the same inside the band as outside.
    @Test func aSceneSavedWithDriversOpensAsAMaskWhereTheyAgree() throws {
        let shared = #"{"source":"crease","rangeMin":0.2,"rangeMax":0.04"#
        let agreeing = try Self.decoded(#"""
            {"roughness":0.6,"metal":0.3,"coat":0.25,"bump":0.7,
             "roughnessDriver":\#(shared),"low":0.9,"high":0.2},
             "metalDriver":\#(shared),"low":0.1,"high":1.0}}
            """#)
        #expect(agreeing.mask.source == .crease)
        #expect(agreeing.roughness == 0.9 && agreeing.mask.roughness == 0.2)
        #expect(agreeing.metal == 0.1 && agreeing.mask.metal == 1.0)
        #expect(agreeing.coat == 0.25 && agreeing.mask.coat == 0.25 && agreeing.mask.bump == 0.7,
                "no Coat driver: the band keeps the surface's coat and texture")
        #expect(agreeing.mask.tintAmount == 0)
        #expect(!agreeing.roughnessDriver.isEnabled && !agreeing.metalDriver.isEnabled)
        #expect(!agreeing.maskSetsBump)

        // Two agree and one doesn't: the two are the mask, the third stays as it was.
        let twoOfThree = try Self.decoded(#"""
            {"roughnessDriver":\#(shared),"low":0.9,"high":0.2},
             "metalDriver":{"source":"cavity","rangeMin":0.1,"rangeMax":0.7,"low":0.0,"high":0.8},
             "coatDriver":\#(shared),"low":0.0,"high":0.5}}
            """#)
        #expect(twoOfThree.mask.source == .crease && twoOfThree.mask.coat == 0.5 && twoOfThree.coat == 0)
        #expect(twoOfThree.metalDriver == MaterialDriver(source: .cavity, rangeMin: 0.1, rangeMax: 0.7, low: 0, high: 0.8))

        // No two alike: nothing is a mask, and every driver is as it was saved.
        let disagreeing = try Self.decoded(#"""
            {"roughness":0.6,
             "roughnessDriver":\#(shared),"low":0.9,"high":0.2},
             "metalDriver":{"source":"crease","rangeMin":0.18,"rangeMax":0.04,"low":0.0,"high":1.0}}
            """#)
        #expect(!disagreeing.mask.isEnabled && disagreeing.roughness == 0.6)
        #expect(disagreeing.roughnessDriver.isEnabled && disagreeing.metalDriver.rangeMin == 0.18)

        // Numbers outside their ranges (a damaged or hand-written file) are brought inside
        // first, so the mask is made from the drivers the scene would have shown: two ranges
        // that start past the limit both start at it, and agree.
        let wild = try Self.decoded(#"""
            {"roughnessDriver":{"source":"crease","rangeMin":9,"rangeMax":0.04,"low":5,"high":0.2},
             "metalDriver":{"source":"crease","rangeMin":7,"rangeMax":0.04,"low":0.1,"high":1.0}}
            """#)
        let limit = Material.gradientBoundRange.upperBound
        let tame = try Self.decoded(#"""
            {"roughnessDriver":{"source":"crease","rangeMin":\#(limit),"rangeMax":0.04,"low":1,"high":0.2},
             "metalDriver":{"source":"crease","rangeMin":\#(limit),"rangeMax":0.04,"low":0.1,"high":1.0}}
            """#)
        #expect(tame.mask.isEnabled && wild.clamped() == tame.clamped())

        // Saved again, a scene is never converted a second time: its drivers are the owner's
        // "own pattern" now, even where they agree.
        var unlinked = Material()
        unlinked.roughnessDriver.source = .rim
        unlinked.metalDriver.source = .rim
        let reopened = try JSONDecoder().decode(Material.self, from: JSONEncoder().encode(unlinked))
        #expect(reopened == unlinked)
        let converted = try JSONDecoder().decode(Material.self, from: JSONEncoder().encode(agreeing))
        #expect(converted == agreeing)
    }

    /// `contents` as a file saved before the mask: no material in it has a `mask` key.
    private static func savedBeforeTheMask(_ contents: SceneFile.Contents) throws -> SceneFile.Contents {
        func withoutMasks(_ json: Any) -> Any {
            if let list = json as? [Any] { return list.map(withoutMasks) }
            guard let object = json as? [String: Any] else { return json }
            return object.filter { $0.key != "mask" }.mapValues(withoutMasks)
        }
        let json = try JSONSerialization.jsonObject(with: SceneFile.data(for: contents))
        return try SceneFile.contents(from: JSONSerialization.data(withJSONObject: withoutMasks(json)))
    }

    /// A scene with these drivers on its Roughness, Metal and Coat (nil: no driver).
    private static func driven(roughness: MaterialDriver? = nil, metal: MaterialDriver? = nil,
                               coat: MaterialDriver? = nil) -> SceneModel {
        var scene = SceneModel()
        if let roughness { scene.material.roughnessDriver = roughness }
        if let metal { scene.material.metalDriver = metal }
        if let coat { scene.material.coatDriver = coat }
        return scene
    }

    /// Roughness, Metal and Coat at a point where Curvature has the value `curvature` and every
    /// other pattern `others`: a driver that is on wins, otherwise the mask's band
    /// (`surfaceColour()` in `PathTracer.h`). Two values, so a band that changes pattern shows.
    private static func finish(of material: Material, curvature: Double, others: Double) -> [Double] {
        func value(of source: Material.GradientSource?) -> Double { source == .curvature ? curvature : others }
        let weight = material.mask.isEnabled ? material.mask.weight(at: value(of: material.mask.source)) : 0
        func one(_ base: Double, _ accent: Double, _ driver: MaterialDriver) -> Double {
            guard driver.isEnabled else { return base + (accent - base) * weight }
            let ramp = rampWeight(value(of: driver.source), min: driver.rangeMin, max: driver.rangeMax)
            return driver.low + (driver.high - driver.low) * ramp
        }
        return [one(material.roughness, material.mask.roughness, material.roughnessDriver),
                one(material.metal, material.mask.metal, material.metalDriver),
                one(material.coat, material.mask.coat, material.coatDriver)]
    }

    /// The largest change in finish from one thousandth of the way between two keys to the
    /// next, anywhere along the patterns: a step shows as a large one.
    private static func largestStep(between first: SceneModel, and second: SceneModel) throws -> Double {
        var timeline = Timeline()
        timeline.addKey(first, at: 0, in: [.surface])
        timeline.addKey(second, at: 4, in: [.surface])
        let clip = try savedBeforeTheMask(SceneFile.Contents(scene: first, timeline: timeline))
        let values = Array(stride(from: -0.1, through: 1.1, by: 0.1))
        func finishes(at step: Int) -> [Double] {
            let material = clip.timeline.scene(at: Double(step) * 0.004, over: clip.scene).material
            return values.flatMap { curvature in
                values.flatMap { finish(of: material, curvature: curvature, others: $0) }
            }
        }
        var largest = 0.0, before = finishes(at: 0)
        for step in 1...1000 {
            let after = finishes(at: step)
            largest = max(largest, zip(before, after).map { abs($0 - $1) }.max() ?? 0)
            before = after
        }
        return largest
    }

    /// A clip saved before the mask plays without a step (found 2026-12-26). Converted
    /// one material at a time, a key whose drivers agree became a mask while its neighbour's,
    /// which don't, stayed own patterns, and the accent dropped out in one frame; and two keys
    /// that became masks on different patterns jumped halfway. Such a file keeps its drivers.
    @Test func anOldClipWhoseKeysConvertDifferentlyKeepsItsDriversAndPlaysWithoutAStep() throws {
        let creases = MaterialDriver(source: .crease, rangeMin: 0.2, rangeMax: 0.04, low: 0.9, high: 0.2)
        let creasesMetal = MaterialDriver(source: .crease, rangeMin: 0.2, rangeMax: 0.04, low: 0, high: 1)
        // The same pattern over another range (two drivers on different patterns switched
        // halfway before the mask too).
        let widerMetal = MaterialDriver(source: .crease, rangeMin: 0.5, rangeMax: 0.04, low: 0, high: 0.8)
        let agreeing = Self.driven(roughness: creases, metal: creasesMetal)
        let disagreeing = Self.driven(roughness: creases, metal: widerMetal)
        #expect(try Self.largestStep(between: agreeing, and: disagreeing) < 0.01,
                "a mask in one key, own patterns in the next")

        let edges = Self.driven(roughness: MaterialDriver(source: .curvature, rangeMin: 0.3, rangeMax: 0.7, low: 0.9, high: 0.1))
        let veins = Self.driven(metal: creasesMetal)
        #expect(try Self.largestStep(between: edges, and: veins) < 0.01, "masks on two patterns")

        // Kept as saved, in every material of the file: the scene, each key and Mixer B.
        var timeline = Timeline()
        timeline.addKey(agreeing, at: 0, in: [.surface])
        timeline.addKey(veins, at: 4, in: [.surface])
        var mixer = Mixer()
        mixer.b = Mixer.Channel(name: "B", from: disagreeing)
        let saved = SceneFile.Contents(scene: agreeing, mixer: mixer, timeline: timeline)
        #expect(try Self.savedBeforeTheMask(saved) == saved)
    }

    /// An old clip whose keys convert alike still opens as masks: the whole-file rule only
    /// holds back a conversion that would add a step. A scene without drivers beside them is
    /// no reason to (a mask fades in from a plain surface as a driver did).
    @Test func anOldClipWhoseKeysConvertAlikeOpensAsMasks() throws {
        func veins(from rangeMin: Double, metal: Double) -> SceneModel {
            Self.driven(roughness: MaterialDriver(source: .crease, rangeMin: rangeMin, rangeMax: 0.04, low: 0.9, high: 0.2),
                        metal: MaterialDriver(source: .crease, rangeMin: rangeMin, rangeMax: 0.04, low: 0, high: metal))
        }
        var timeline = Timeline()
        timeline.addKey(veins(from: 0.2, metal: 1), at: 0, in: [.surface])
        timeline.addKey(veins(from: 0.3, metal: 0.6), at: 4, in: [.surface])
        let clip = try Self.savedBeforeTheMask(SceneFile.Contents(scene: SceneModel(), timeline: timeline))
        let keys = try #require(clip.timeline.tracks.first { $0.name == .surface }).keys.map(\.scene.material)
        #expect(keys.count == 2 && keys.allSatisfy { $0.mask.source == .crease && !$0.hasMaterialDrivers })
        #expect(!clip.scene.material.mask.isEnabled)
        #expect(try Self.largestStep(between: veins(from: 0.2, metal: 1), and: veins(from: 0.3, metal: 0.6)) < 0.01)
    }

    /// A mask on at one end of a blend grows out of the other end's base finish, with no tint
    /// yet, so nothing pops; and this is what a blend between driver scenes did.
    @Test func aMaskAtOneEndOfABlendGrowsOutOfTheBaseFinish() {
        var plain = Material()
        plain.roughness = 0.8
        plain.bump = 0.4
        var masked = Material()
        masked.mask = MaterialMask(source: .curvature, position: 0.7, width: 0.2, feather: 0.05, roughness: 0.2,
                                   metal: 1, coat: 0.6, bump: 0, tint: [1, 0.5, 0], tintAmount: 0.8)
        for (mix, share) in [(Material.blend(plain, masked, 0.25).mask, 0.25), (Material.blend(masked, plain, 0.75).mask, 0.25)] {
            #expect(mix.source == .curvature && mix.position == 0.7 && mix.width == 0.2 && mix.feather == 0.05)
            #expect(abs(mix.roughness - (0.8 + (0.2 - 0.8) * share)) < 1e-9)
            #expect(abs(mix.metal - share) < 1e-9 && abs(mix.coat - 0.6 * share) < 1e-9)
            #expect(abs(mix.bump - 0.4 * (1 - share)) < 1e-9 && abs(mix.tintAmount - 0.8 * share) < 1e-9)
            #expect(mix.tint == [1, 0.5, 0])
        }
        // On at both ends: the band and the accent move straight, the pattern switches halfway.
        var other = masked
        other.mask.source = .cavity
        other.mask.position = 0.3
        #expect(Material.blend(masked, other, 0.49).mask.source == .curvature)
        #expect(Material.blend(masked, other, 0.51).mask.source == .cavity)
        #expect(abs(Material.blend(masked, other, 0.5).mask.position - 0.5) < 1e-9)
    }

    /// A material for the whole surface switches the mask off and no longer matches with one on;
    /// Glitter smoothing and Coat roughness count the accent's shine and coat; and Mutate moves
    /// the accent only while the mask is on, so other scenes mutate as they did.
    @Test func theMaskCountsAsFinishForMaterialsShineAndMutate() {
        var material = Material()
        #expect(!material.hasShine && !material.coatRoughnessShows)
        material.mask.source = .curvature
        material.mask.coat = 0.5
        #expect(material.hasShine && material.coatRoughnessShows)
        material.metalDriver.source = .rim
        material.metalDriver.high = 0
        material.mask.roughness = 1
        material.mask.coat = 0
        #expect(!material.hasShine, "Metal has a pattern of its own: the accent's Metal shows nowhere")

        let chalk = Material().applying(.chalk)
        var maskedChalk = chalk
        maskedChalk.mask.source = .cavity
        #expect(chalk.matches(.chalk) && !maskedChalk.matches(.chalk))
        #expect(!maskedChalk.applying(.chalk).mask.isEnabled)

        var scene = SceneModel()
        let before = Mutation.apply(.surface, strength: .medium, to: scene, seed: 7).material
        scene.material.mask.roughness = 0.4
        #expect(Mutation.apply(.surface, strength: .medium, to: scene, seed: 7).material.mask.roughness == 0.4)
        var expected = before
        expected.mask.roughness = 0.4
        #expect(Mutation.apply(.surface, strength: .medium, to: scene, seed: 7).material == expected)
        scene.material.mask.source = .crease
        #expect(Mutation.apply(.surface, strength: .medium, to: scene, seed: 7).material.mask.roughness != 0.4)
        // As for the base finish, a gentle mutation adds no metal or coat where the accent has none.
        scene.material.mask.metal = 0
        let gentle = Mutation.apply(.surface, strength: .gentle, to: scene, seed: 7).material.mask
        #expect(gentle.metal == 0 && gentle.coat == 0)

        // A texture that shows only in the mask's band still counts as that end's in a blend.
        var banded = Material()
        banded.mask.source = .curvature
        banded.mask.bump = 1
        banded.bumpPattern = .pores
        var strata = Material()
        strata.bump = 0.5
        strata.bumpPattern = .strata
        #expect(Material.blend(banded, strata, 0.01).bumpPattern == .pores)
    }
}

/// The Material Mask's band bar (step 70e-2): where a press lands, what a drag does, and the
/// histogram the bar is drawn over.
@Suite(.tags(.model))
struct MaskBandBarTests {
    let bar = MaskBandBar(span: 0...1)
    let band = MaterialMask(source: .curvature, position: 0.5, width: 0.2, feather: 0.05)  // 0.4…0.6

    @Test func aPressTakesAnEdgeTheBodyOrBringsTheBandOver() {
        let reach = 0.02
        #expect(bar.part(at: 0.5, of: band, reach: reach) == .body)
        #expect(bar.part(at: 0.39, of: band, reach: reach) == .lowEdge)
        #expect(bar.part(at: 0.41, of: band, reach: reach) == .lowEdge)
        #expect(bar.part(at: 0.61, of: band, reach: reach) == .highEdge)
        #expect(bar.part(at: 0.2, of: band, reach: reach) == .outside)
        #expect(bar.part(at: 0.9, of: band, reach: reach) == .outside)

        // A hairline band still has a body to slide it by, between its two edges.
        var hairline = band
        hairline.width = 0.004
        #expect(bar.part(at: 0.5, of: hairline, reach: reach) == .body)
        #expect(bar.part(at: 0.49, of: hairline, reach: reach) == .lowEdge)
        #expect(bar.part(at: 0.51, of: hairline, reach: reach) == .highEdge)

        // A band converted from a driver reaches past the bar's end: that edge can't be held,
        // and a press at the bar's very end slides the band.
        let converted = MaterialMask(source: .crease, position: -0.06, width: 0.52, feather: 0.16)  // −0.32…0.2
        #expect(bar.part(at: 0, of: converted, reach: reach) == .body)
        #expect(bar.part(at: 0.2, of: converted, reach: reach) == .highEdge)
    }

    @Test func aDragSlidesTheBandOrMovesOneEdgeAlone() {
        let slid = bar.dragged(band, by: .body, from: 0.45, to: 0.65)
        #expect(slid.position.isClose(to: 0.7) && slid.width == band.width)

        let widened = bar.dragged(band, by: .lowEdge, from: 0.4, to: 0.1)
        #expect(widened.lowEdge.isClose(to: 0.1) && widened.highEdge.isClose(to: band.highEdge))
        let narrowed = bar.dragged(band, by: .highEdge, from: 0.6, to: 0.5)
        #expect(narrowed.lowEdge.isClose(to: band.lowEdge) && narrowed.highEdge.isClose(to: 0.5))
        // An edge is held from a few points away: a press there that doesn't move changes
        // nothing, and the edge then moves by as much as the pointer, not to it.
        #expect(bar.dragged(band, by: .lowEdge, from: 0.39, to: 0.39) == band)
        #expect(bar.dragged(band, by: .highEdge, from: 0.61, to: 0.71).highEdge.isClose(to: 0.7))
        // An edge dragged past the other closes the band there; it doesn't turn inside out.
        let closed = bar.dragged(band, by: .lowEdge, from: 0.4, to: 0.9)
        #expect(closed.width == 0 && closed.position.isClose(to: band.highEdge))

        // A press off the band brings its middle to the pointer, at the width it had.
        let brought = bar.dragged(band, by: .outside, from: 0.9, to: 0.9)
        #expect(brought.position == 0.9 && brought.width == band.width)

        // Nothing leaves its range, however far the pointer goes; only place and width change.
        let far = bar.dragged(band, by: .highEdge, from: 0.6, to: 1000)
        #expect(MaterialMask.widthRange.contains(far.width) && MaterialMask.positionRange.contains(far.position))
        var same = far
        (same.position, same.width) = (band.position, band.width)
        #expect(same == band)

        // On another span the same arithmetic holds: the bar's ends are just other values.
        let wide = MaskBandBar(span: -1...3)
        #expect(wide.fraction(of: 1) == 0.5 && wide.value(atFraction: 0.25) == 0)
    }

    @Test func theOutlineRisesOverTheFeatherAndStaysLowWhenTheFeatherIsWide() {
        let outline = bar.outline(of: band)
        #expect(outline[0].weight == 0 && outline[1].weight.isClose(to: 1) && outline[2].weight.isClose(to: 1)
                && outline[3].weight == 0)
        #expect(outline[1].fraction.isClose(to: 0.45) && outline[2].fraction.isClose(to: 0.55))
        var sharp = band
        sharp.feather = 0
        #expect(bar.outline(of: sharp).map(\.weight) == [1, 1, 1, 1])
        // A feather wider than half the band: the slopes meet at the middle, below full weight.
        var soft = band
        soft.feather = 0.4
        let peak = bar.outline(of: soft)[1]
        #expect(peak.fraction.isClose(to: 0.5) && peak.weight.isClose(to: 0.25))
    }

    /// The histogram counts the fractal's pixels only, along a span that is 0…1 for a pattern
    /// that stays inside it and fitted to the values in view for the others; a span handed in
    /// (the one a moving picture keeps) is used as it is.
    @Test func theHistogramCountsTheFractalAlongASpanThatFitsWhatIsInView() {
        func pixels(_ values: [Float], sky: Int = 0) -> [DriverImage.Pixel] {
            values.map { DriverImage.Pixel(0, 0, $0, 1) } + Array(repeating: DriverImage.Pixel(0, 0, 0.5, 0), count: sky)
        }
        let unit = MaskHistogram(samples: pixels([0.1, 0.1, 0.9], sky: 50), source: .curvature)
        #expect(unit.span == 0...1 && unit.total == 3)
        #expect(unit.bins[12] == 2 && unit.bins[115] == 1)
        #expect(unit.heights[12] == 1 && unit.heights[115] > 0.7)  // square roots: the thin one still shows

        // Radial's values depend on the shape: the bar spans them, at round numbers.
        let values = (0..<400).map { 0.31 + Float($0) / 400 * 1.06 }  // 0.31…1.37
        let fitted = MaskHistogram(samples: pixels(values), source: .radial)
        #expect(fitted.span == 0.2...1.4)
        #expect(fitted.below == 0 && fitted.above == 0 && fitted.total == 400)
        // A few stray pixels far out don't squeeze the rest into a corner; they are counted apart.
        let strayed = MaskHistogram(samples: pixels(values + [40]), source: .radial)
        #expect(strayed.span == 0.2...1.4 && strayed.above == 1)

        let kept = MaskHistogram(samples: pixels([0.1, 0.5, 2.5]), source: .radial, span: 0...2)
        #expect(kept.span == 0...2 && kept.above == 1 && kept.total == 3)
        #expect(MaskHistogram(samples: pixels([], sky: 9), source: .radial).total == 0)
    }
}

private extension Double {
    func isClose(to other: Double) -> Bool { abs(self - other) < 1e-9 }
}

/// The Material Mask in the path tracer (step 70e-1): the accent lands inside the band and
/// nowhere else, a mask made from drivers gives their picture, and no light is created.
@Suite(.tags(.gpu))
@MainActor
struct MaterialMaskRenderTests {
    private static let width = 96
    private static let height = 64

    private static func render(_ scene: SceneModel, samples: Int, debugView: DebugView = .shaded) -> PixelImage {
        PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: width, height: height, samples: samples, scene: scene, debugView: debugView))
    }

    /// The most any colour channel of any pixel differs, in 8-bit steps.
    private static func largestDifference(_ a: PixelImage, _ b: PixelImage) -> Int {
        zip(a.bytes, b.bytes).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) }
    }

    /// Show Mask and the picture agree about where the band is: with sharp edges every pixel
    /// of the fractal is white (and has the accent's tint for its colour) or black (and keeps
    /// the colour it has without a mask), and both kinds are in view.
    @Test func theAccentLandsWhereShowMaskIsWhite() {
        let plain = SceneModel()
        var masked = plain
        masked.material.mask = MaterialMask(source: .curvature, position: 0.75, width: 0.5, feather: 0,
                                            roughness: 1, metal: 0, coat: 0, bump: 0, tint: [1, 0, 0], tintAmount: 1)
        let view = Self.render(masked, samples: 1, debugView: .mask)
        let colours = Self.render(masked, samples: 1, debugView: .albedo)
        let plainColours = Self.render(plain, samples: 1, debugView: .albedo)
        let plainView = Self.render(plain, samples: 1, debugView: .mask)
        var white = 0, black = 0, wrong = 0
        for i in stride(from: 0, to: view.bytes.count, by: 4) {
            let grey = view.bytes[i], isGrey = view.bytes[i + 1] == grey && view.bytes[i + 2] == grey
            let colour = Array(colours.bytes[i..<i + 3])
            if isGrey && grey == 255 {
                white += 1
                if colour != [0, 0, 255] { wrong += 1 }  // B, G, R: the red tint
            } else if isGrey && grey == 0 {
                black += 1
                if colour != Array(plainColours.bytes[i..<i + 3]) { wrong += 1 }
            } else if colour != Array(plainColours.bytes[i..<i + 3]) {
                wrong += 1  // the dark blue of the sky: no colour of the mask's there
            }
            if plainView.bytes[i] == 255 { wrong += 1 }  // no mask: nothing is white
        }
        #expect(white > 100 && black > 100, "both finishes are in view: \(white) accent pixels, \(black) base")
        #expect(wrong == 0, "\(wrong) pixels where Show Mask and the surface colour disagree")
    }

    /// The owner's condition for replacing the drivers: a scene saved with them looks as it did.
    /// A rising ramp on Curvature and a falling one on Creases (the vein palettes' kind), each
    /// rendered as drivers and as the mask the decoder makes of them. Not asked to be the same
    /// to the bit: the band's edge reaches the GPU by another sum than the driver's Min did.
    @Test func aMaskMadeFromDriversGivesTheirPicture() throws {
        var rising = SceneModel()
        rising.material.bump = 0.5
        rising.material.roughnessDriver = MaterialDriver(source: .curvature, rangeMin: 0.3, rangeMax: 0.7, low: 0.9, high: 0.1)
        rising.material.metalDriver = MaterialDriver(source: .curvature, rangeMin: 0.3, rangeMax: 0.7, low: 0, high: 1)
        rising.material.coatDriver = MaterialDriver(source: .curvature, rangeMin: 0.3, rangeMax: 0.7, low: 0.1, high: 0.7)
        var falling = SceneModel()
        falling.material.roughnessDriver = MaterialDriver(source: .crease, rangeMin: 0.20, rangeMax: 0.04, low: 0.88, high: 0.2)
        falling.material.metalDriver = MaterialDriver(source: .crease, rangeMin: 0.20, rangeMax: 0.04, low: 0, high: 1)
        for (name, driven) in [("rising", rising), ("falling", falling)] {
            var masked = driven
            masked.material.replaceSharedDriversWithMask()
            #expect(masked.material.mask.isEnabled && !masked.material.hasMaterialDrivers)
            let before = Self.render(driven, samples: 8), after = Self.render(masked, samples: 8)
            #expect(Self.largestDifference(before, after) <= 1, "\(name): the mask's picture differs from its drivers'")
            let plain = Self.render(SceneModel(), samples: 8)
            #expect(Self.largestDifference(before, plain) > 30, "\(name): the drivers show in this view")
        }
    }

    /// The accent's own Micro-bump shows (a smooth band in grainy stone and the reverse), and a
    /// mask with every finish and a white tint creates no light in a white furnace.
    @Test func theAccentHasItsOwnMicroBumpAndCreatesNoLight() throws {
        var grainy = SceneModel()
        grainy.material.roughness = 0.4
        grainy.material.bump = 1
        grainy.material.bumpSize = 0.12  // coarse enough to show in a picture this small
        grainy.material.mask = MaterialMask(source: .curvature, position: 0.75, width: 0.5, feather: 0.1,
                                            roughness: 0.4, metal: 0, coat: 0, bump: 1)
        let allGrain = Self.render(grainy, samples: 8)
        grainy.material.mask.bump = 0
        #expect(Self.largestDifference(allGrain, Self.render(grainy, samples: 8)) > 20, "a smooth band in grainy stone")
        grainy.material.bump = 0
        let allSmooth = Self.render(grainy, samples: 8)
        grainy.material.mask.bump = 1
        #expect(Self.largestDifference(allSmooth, Self.render(grainy, samples: 8)) > 20, "a grainy band in smooth stone")

        var furnace = FurnaceTests.furnace(Fractal.reference)
        furnace.material.bump = 0.3
        furnace.material.mask = MaterialMask(source: .curvature, position: 0.6, width: 0.6, feather: 0.2,
                                             roughness: 0.1, metal: 1, coat: 0.9, bump: 1.5, tint: [1, 1, 1], tintAmount: 1)
        try FurnaceTests.expectNoLightCreated(FurnaceTests.averages(furnace))
    }
}
