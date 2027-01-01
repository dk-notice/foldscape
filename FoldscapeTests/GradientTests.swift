import CoreGraphics
import Foundation
import ImageIO
import simd
import SwiftUI
import Testing
import UniformTypeIdentifiers
@testable import Foldscape

/// The gradient colouring's model side (step 13b): the ramp, the named sets, blending.
@Suite(.tags(.model))
nonisolated struct GradientTests {
    @Test(arguments: [SIMD3<Double>(0, 0, 0), [1, 1, 1], [0.5, 0.2, 0.1], [0.05, 0.6, 0.9]])
    func oklabRoundTrip(_ colour: SIMD3<Double>) {
        #expect(simd_distance(Oklab.toLinear(Oklab.fromLinear(colour)), colour) < 1e-6)
    }

    @Test func whiteIsLightnessOneWithNoHue() {
        #expect(simd_distance(Oklab.fromLinear([1, 1, 1]), [1, 0, 0]) < 1e-4)
    }

    /// Each colour sits at its own place on the loop, and the loop comes back to the first.
    @Test func rampPassesThroughEveryColourAndLoops() {
        var material = Material()
        material.applyGradient(GradientSet.kaleido.colours)
        let count = material.gradientCount
        for index in 0..<count {
            let colour = material.gradientColour(at: Double(index) / Double(count))
            #expect(simd_distance(colour, material.gradientColours[index]) < 1e-6)
        }
        #expect(simd_distance(material.gradientColour(at: 1), material.gradientColour(at: 0)) < 1e-6)
        #expect(simd_distance(material.gradientColour(at: 2.3), material.gradientColour(at: 0.3)) < 1e-9)
    }

    /// A blend between two colours of equal lightness stays at that lightness in Oklab (in linear
    /// RGB, teal to magenta would dip towards grey halfway).
    @Test func rampKeepsLightnessBetweenColours() {
        var material = Material()
        let teal = Oklab.toLinear([0.6, -0.06, -0.02]), magenta = Oklab.toLinear([0.6, 0.1, -0.04])
        material.applyGradient([teal, magenta])
        #expect(abs(Oklab.fromLinear(material.gradientColour(at: 0.25)).x - 0.6) < 1e-6)
    }

    @Test func applyingASetKeepsTheRestForLater() {
        var material = Material()
        material.applyGradient(GradientSet.geode.colours)
        #expect(material.gradientCount == 3)
        #expect(Array(material.gradientColours.prefix(3)) == GradientSet.geode.colours)
        #expect(Array(material.gradientColours.dropFirst(3)) == Array(Material.defaultGradientColours.dropFirst(3)))
    }

    /// Every named set fits: two to five colours, each a valid reflectance.
    @Test func setsAreValid() {
        // The inspector tells sets apart by name.
        #expect(Set(GradientSet.all.map(\.name)).count == GradientSet.all.count)
        for set in GradientSet.all {
            #expect(Material.gradientCountRange.contains(set.colours.count), "\(set.name)")
            #expect(set.colours.allSatisfy { $0.clampedComponents(to: Material.colourRange) == $0 }, "\(set.name)")
        }
    }

    /// Resampling keeps the ramp: four colours read at five steps give the same colours there.
    @Test func resampledStopsLieOnTheRamp() {
        var material = Material()
        material.applyGradient(GradientSet.earth.colours)
        let stops = material.gradientStops(5)
        for (index, stop) in stops.enumerated() {
            #expect(simd_distance(stop, material.gradientColour(at: Double(index) / 5)) < 1e-12)
        }
        #expect(material.gradientStops(4) == Array(material.gradientColours.prefix(4)))
    }

    /// A blend between ramps of different counts starts from the picture it had (review #14):
    /// the shorter ramp, padded to the longer count, is the same ramp all along the bar. Each
    /// half of a split segment used to get a midpoint of 0.5, which moved a Step ramp's band
    /// edges a quarter of a segment and shifted a Smooth ramp's colours.
    @Test(arguments: Foldscape.Material.GradientCurve.allCases, [false, true])
    func aRampPaddedForABlendIsTheSameRamp(curve: Foldscape.Material.GradientCurve, clamp: Bool) {
        var material = Material()
        material.applyGradientSet(.carmine)
        material.setGradientClamp(clamp)
        material.gradientCurve = curve
        _ = material.moveGradientStopPosition(from: 1, to: 0.21)
        material.setGradientMidpoint(at: 0, to: 0.3)
        material.gradientEmissions[1] = 2
        let ramp = GradientRamp(material)
        for count in (material.gradientCount + 1)...Material.gradientColourCount {
            let stops = material.expandedGradientStops(to: count)
            var padded = material
            padded.gradientCount = count
            for index in 0..<count {
                padded.gradientColours[index] = stops.colours[index]
                padded.gradientEmissions[index] = stops.emissions[index]
                padded.gradientPositions[index] = stops.positions[index]
                padded.gradientMidpoints[index] = stops.midpoints[index]
            }
            let paddedRamp = GradientRamp(padded)
            var worst = 0.0
            for step in 0...2000 {
                let u = Double(step) / 2000
                worst = max(worst, simd_distance(ramp.colour(at: u), paddedRamp.colour(at: u)),
                            abs(ramp.emission(at: u) - paddedRamp.emission(at: u)))
            }
            #expect(worst < 1e-9, "padded to \(count) stops")
        }
    }

    /// Blending gradients pads the shorter ramp to the larger stop count and blends straight.
    @Test func blendCrossfadesTheTwoColourings() {
        var a = Material(), b = Material()
        a.applyGradient(GradientSet.earth.colours)
        b.applyGradient(GradientSet.kaleido.colours)
        b.gradientOffset = 1
        let mix = Material.blend(a, b, 0.25)
        #expect(mix.gradientCount == 5)  // the shorter ramp is padded to five stops
        #expect(mix.gradientOffset == 0.25)  // straight, so a key from 0 to 1 runs a whole loop
        #expect(simd_distance(mix.gradientColours[0], Blend.vector(a.gradientColours[0], b.gradientColours[0], 0.25)) < 1e-6)
    }

    /// Every mood has curated palettes, and optional emissions match stop counts.
    @Test func curatedPalettesCoverAllMoodsAndValidMetadata() {
        for mood in GradientSet.Mood.allCases {
            #expect(!GradientSet.sets(in: mood).isEmpty, "\(mood.name) should have palettes")
        }
        for set in GradientSet.all {
            if let emissions = set.emissions {
                #expect(emissions.count == set.colours.count, "\(set.name) emissions length")
                #expect(emissions.allSatisfy { Material.emissionRange.contains($0) }, "\(set.name) emissions range")
            }
        }
    }

    /// Applying an emissive palette enables emission; switching to a plain palette clears it.
    /// Applying a metallic-vein palette sets its matching gradient source and a Material Mask
    /// for the metal; switching to a plain palette takes those veins away and leaves the
    /// Finish section as it was.
    @Test func applyingCuratedSetsHandlesEmissionsAndMetallicVeins() throws {
        var material = Material()
        material.applyGradientSet(.magmaCore)
        #expect(material.gradientCount == GradientSet.magmaCore.colours.count)
        #expect(material.gradientEmissions[0] > 0)
        #expect(!material.mask.isEnabled)

        // Switching to a plain palette clears stray emissions.
        material.applyGradientSet(.travertine)
        #expect(material.gradientEmissions.allSatisfy { $0 == 0 })

        // Applying a metallic-vein palette aligns gradientSource and sets its veins as a Material
        // Mask (two drivers until step 70e-1): metal along the creases, the stone around it
        // matte, and the scene's own coat and texture inside the band as outside it.
        material.coat = 0.3
        material.bump = 0.4
        material.applyGradientSet(.basaltGold)
        #expect(material.gradientSource == .crease)
        #expect(material.mask.source == .crease && material.mask.metal == 1 && material.mask.roughness == 0.20)
        #expect(material.roughness == 1 && material.metal == 0 && material.coat == 0.3,
                "the palette sets the accent only: the surface around the veins keeps its finish")
        #expect(material.mask.coat == 0.3 && material.mask.bump == 0.4)
        #expect(material.mask.weight(at: 0.04) == 1 && material.mask.weight(at: 0) == 1, "all metal in the crease")
        #expect(material.mask.weight(at: 0.18) == 0 && material.mask.weight(at: 1) == 0, "none away from it")
        #expect(!material.metalDriver.isEnabled && !material.roughnessDriver.isEnabled)

        // Switching to a plain palette takes those veins away again, and leaves a mask made by hand.
        material.applyGradientSet(.jadeite)
        #expect(!material.mask.isEnabled)
        // In a scene saved before the mask a palette's veins are still its two drivers: those
        // go too, and an own pattern made by hand stays.
        let veins = try #require(GradientSet.kintsugi.veins)
        material.roughnessDriver = veins.before.roughness
        material.metalDriver = veins.before.metal
        material.applyGradientSet(.jadeite)
        #expect(!material.roughnessDriver.isEnabled && !material.metalDriver.isEnabled)
        material.metalDriver = MaterialDriver(source: .rim, rangeMin: 0.2, rangeMax: 0.9, low: 0, high: 1)
        material.applyGradientSet(.travertine)
        #expect(material.metalDriver.isEnabled)
        material.metalDriver.source = nil
        material.mask.source = .curvature
        let byHand = material.mask
        material.applyGradientSet(.travertine)
        #expect(material.mask == byHand)
        material.mask.source = nil

        // Colors Only (step 70c): a palette replaces the colors and leaves the glow, the source
        // and the drivers of the scene alone, whether it would have set them or cleared them.
        // Where the colors land stays too: the Curve, and the stops' places when the palette
        // has as many stops (with another number they are spaced evenly, as for any palette).
        material.applyGradientSet(.basaltGold)
        material.gradientEmissions[1] = 3
        material.gradientCurve = .step
        material.gradientPositions[1] = 0.31
        material.gradientMidpoints[0] = 0.7
        material = material.clamped()
        #expect(GradientSet.jadeite.colours.count == material.gradientCount)
        #expect(GradientSet.carmine.colours.count != material.gradientCount)
        for set in [GradientSet.jadeite, .magmaCore, .carmine] {
            var recoloured = material
            recoloured.applyGradientSet(set, coloursOnly: true)
            #expect(recoloured.matchesGradient(set))
            #expect(recoloured.gradientCurve == .step)
            var expected = material
            expected.applyGradient(set.colours)
            expected.gradientCurve = .step
            if set.colours.count == material.gradientCount {
                expected.gradientPositions = material.gradientPositions
                expected.gradientMidpoints = material.gradientMidpoints
                #expect(recoloured.gradientPositions[1] == 0.31)
            }
            #expect(recoloured == expected)
            #expect(recoloured.gradientEmissions == material.gradientEmissions)
            #expect(recoloured.gradientSource == .crease)
            #expect(recoloured.metalDriver == material.metalDriver)
            #expect(recoloured.roughnessDriver == material.roughnessDriver)
        }
    }

    /// The Palette Library's Colors Only switch (step 70c) governs all three ways it brings in a
    /// palette, each still one undo step, and is remembered for the next launch.
    @MainActor
    @Test func coloursOnlyKeepsGlowAndDriversForATileAndHarmonizeAndIsRemembered() {
        let defaults = UserDefaults.ephemeral()
        let state = AppState.forTests(userDefaults: defaults)
        let undoManager = UndoManager.groupedByHand()
        state.undoManager = undoManager
        let inspector = Inspector(state: state)
        inspector.applyGradientSet(.basaltGold)
        state.set(\.material.gradientEmissions, to: [0, 3, 0, 0, 0, 0, 0, 0], actionName: "Change Glow")
        let tuned = state.scene.material
        #expect(tuned.mask.isEnabled)

        state.workspace.appliesColoursOnly = true
        undoManager.asOneEvent { inspector.applyGradientSet(.jadeite) }
        var recoloured = state.scene.material
        #expect(recoloured.matchesGradient(.jadeite))
        #expect(recoloured.gradientEmissions == tuned.gradientEmissions)
        #expect(recoloured.mask == tuned.mask)
        undoManager.undo()
        #expect(state.scene.material == tuned)

        undoManager.asOneEvent { inspector.applyHarmonizedGradient() }
        recoloured = state.scene.material
        #expect(recoloured.gradientColours != tuned.gradientColours)
        #expect(recoloured.gradientEmissions == tuned.gradientEmissions)
        #expect(recoloured.mask == tuned.mask)

        // Off again, a plain palette clears them as it always did.
        #expect(AppState.forTests(userDefaults: defaults).workspace.appliesColoursOnly)
        state.workspace.appliesColoursOnly = false
        inspector.applyGradientSet(.jadeite)
        #expect(!state.scene.material.mask.isEnabled)
        #expect(state.scene.material.gradientEmissions.allSatisfy { $0 == 0 })
        #expect(!AppState.forTests(userDefaults: defaults).workspace.appliesColoursOnly)
    }

    /// The 3×8 Palette Library holds 24 distinct built-in palettes (including Essentials),
    /// matching the active scene until a stop is edited and stepping cleanly across neighbors.
    @Test func paletteLibraryHasTwentyFourDistinctSetsWithMatchingAndGridSteps() {
        #expect(GradientSet.all.count == 24)
        #expect(GradientSet.sets(in: .essentials).map(\.name) == ["Graphite", "Blue Hour", "Carmine"])

        // Every palette matches only itself after being applied, and clears once edited.
        var material = Material()
        #expect(GradientSet.matching(material) == .deepPastels)
        for set in GradientSet.all {
            material.applyGradientSet(set)
            #expect(GradientSet.matching(material) == set, "\(set.name) should match uniquely")
        }
        material.applyGradientSet(.carmine)
        material.gradientColours[1] = [0.2, 0.5, 0.3]
        #expect(GradientSet.matching(material) == nil)

        // Extras summary distinguishes plain, emissive, and driver palettes.
        #expect(GradientSet.carmine.extrasSummary == nil)
        #expect(GradientSet.magmaCore.extrasSummary?.contains("glow") == true)
        #expect(GradientSet.basaltGold.extrasSummary?.contains("Roughness & Metal") == true)

        // Neighbor stepping respects grid edges (3 columns × 8 rows).
        #expect(GradientSet.neighborIndex(from: 0, by: -1) == nil)
        #expect(GradientSet.neighborIndex(from: 0, by: 1) == 1)
        #expect(GradientSet.neighborIndex(from: 0, by: 3) == 3)
        #expect(GradientSet.neighborIndex(from: 23, by: 1) == nil)
        #expect(GradientSet.neighborIndex(from: 21, by: 3) == nil)
    }

    /// The Palette Library steps on a plain arrow press. An arrow key's press always carries
    /// the numeric-pad and function flags (raw value 96, logged from the app), which a test for
    /// "no modifiers" took for held keys: the arrows did nothing. A held ⇧, ⌥, ⌃ or ⌘ still
    /// leaves the press to others.
    @Test func anArrowKeysOwnFlagsAreNotHeldKeys() {
        let arrow = EventModifiers(rawValue: 96)
        #expect(arrow == [.numericPad, .function])
        #expect(arrow.holdNoKey)
        #expect(EventModifiers().holdNoKey)
        for held in [EventModifiers.shift, .option, .control, .command] {
            #expect(!arrow.union(held).holdNoKey)
        }
    }

    /// Reverse, move, and remove keep each stop's paired Emission attached.
    @Test func stopOperationsKeepPairedFinishAndEmissionTogether() {
        var material = Material()
        material.gradientCount = 3
        material.gradientColours[0] = [0.1, 0.2, 0.3]
        material.gradientColours[1] = [0.4, 0.5, 0.6]
        material.gradientColours[2] = [0.7, 0.8, 0.9]
        material.gradientColours[3] = [0.2, 0.2, 0.2]
        material.gradientEmissions[0] = 3.0
        material.gradientEmissions[1] = 0.0
        material.gradientEmissions[2] = 6.0

        // Reverse flips only the active 3 stops; tail slot 3 stays untouched.
        material.reverseGradient()
        #expect(material.gradientColours[0] == [0.7, 0.8, 0.9])
        #expect(material.gradientEmissions[0] == 6.0)
        #expect(material.gradientColours[2] == [0.1, 0.2, 0.3])
        #expect(material.gradientEmissions[2] == 3.0)
        #expect(material.gradientColours[3] == [0.2, 0.2, 0.2])

        // Move stop 0 right swaps with stop 1 (and rejects moving left from 0).
        let movedLeft = material.moveGradientStop(from: 0, by: -1)
        #expect(!movedLeft)
        let movedRight = material.moveGradientStop(from: 0, by: 1)
        #expect(movedRight)
        #expect(material.gradientColours[1] == [0.7, 0.8, 0.9])
        #expect(material.gradientEmissions[1] == 6.0)

        // Remove stop 1 shifts stop 2 into slot 1, drops count to 2, and refuses below 2.
        let removedFirst = material.removeGradientStop(at: 1)
        #expect(removedFirst)
        #expect(material.gradientCount == 2)
        #expect(material.gradientColours[1] == [0.1, 0.2, 0.3])
        #expect(material.gradientEmissions[1] == 3.0)
        let removedBelowMin = material.removeGradientStop(at: 0)
        #expect(!removedBelowMin)
    }

    /// Oklab LCH tuning preserves identity, neutralizes chroma at -1, and keeps colours valid.
    @Test func gradientTuneTransformsInOklabAndClamps() {
        var material = Material()
        material.applyGradientSet(.redrock)

        #expect(material.tuningGradient(GradientTune()) == material)

        let grey = material.tuningGradient(GradientTune(chromaScale: -1.0))
        for index in 0..<grey.gradientCount {
            let lab = Oklab.fromLinear(grey.gradientColours[index])
            #expect(hypot(lab.y, lab.z) < 1e-3)
        }

        let shifted = material.tuningGradient(GradientTune(hueDegrees: 120, chromaScale: 0.2, lightnessOffset: 0.1))
        for index in 0..<shifted.gradientCount {
            let c = shifted.gradientColours[index]
            #expect(c.clampedComponents(to: Material.colourRange) == c)
            #expect(simd_distance(c, material.gradientColours[index]) > 0.01)
        }
    }

    /// Harmonized random palettes are deterministic per seed and stay within 3D-safe reflectance.
    @Test func harmonizedGradientIsDeterministicAndReflectanceSafe() {
        let first = Material.harmonizedGradient(seed: 42)
        let repeatFirst = Material.harmonizedGradient(seed: 42)
        let second = Material.harmonizedGradient(seed: 99)
        #expect(first == repeatFirst)
        #expect(first != second)
        for seed in UInt64(1)...20 {
            let stops = Material.harmonizedGradient(seed: seed)
            #expect(Material.gradientCountRange.contains(stops.count))
            for colour in stops {
                #expect(colour.clampedComponents(to: 0.01...0.82) == colour)
            }
        }
    }

    /// PhotoPaletteExtractor extracts deterministic, lightness-sorted, 3D-safe stops from a PNG
    /// and rejects invalid data cleanly.
    @Test func photoPaletteExtractorDecodesPNGAndRejectsGarbage() throws {
        #expect(PhotoPaletteExtractor.extract(from: Data("not an image".utf8)) == nil)
        #expect(PhotoPaletteExtractor.extract(from: URL(filePath: "/nonexistent/foldscape-missing.png")) == nil)
        #expect(PhotoPaletteExtractor.extract(from: try #require(URL(string: "https://example.com/image.png"))) == nil)

        // Synthesize a 4-quadrant PNG (deep navy, terracotta, sage, warm cream).
        let pngData = try makeFourQuadrantPNG()
        let stops = try #require(PhotoPaletteExtractor.extract(from: pngData, count: 4))
        let repeatStops = try #require(PhotoPaletteExtractor.extract(from: pngData, count: 4))
        #expect(stops == repeatStops)
        #expect(stops.count == 4)
        for stop in stops {
            #expect(stop.clampedComponents(to: 0.01...0.82) == stop)
        }
        // Stops are sorted dark-to-light in Oklab.
        let lightnesses = stops.map { Oklab.fromLinear($0).x }
        #expect(lightnesses == lightnesses.sorted())

        // Also works via file URL in temp directory.
        let tempURL = FileManager.default.temporaryDirectory.appending(path: "foldscape-palette-test-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        try pngData.write(to: tempURL)
        let fromURL = try #require(PhotoPaletteExtractor.extract(from: tempURL, count: 4))
        #expect(fromURL == stops)
    }

    /// Custom stop positions, midpoints, curves (`Smooth`/`Linear`/`Step`), insert/move/duplicate/remove,
    /// and 8-stop ramps behave predictably and keep Swap A ↔ B symmetric when blending.
    @Test func customPositionsMidpointsCurvesAndBlendingWork() {
        var material = Material()
        material.applyGradientSet(.carmine)  // 3 stops: ivory, crimson, ivory
        material.setGradientClamp(true)
        #expect(material.gradientPositions.prefix(3).elementsEqual([0.0, 0.5, 1.0]))

        // Squeeze the outer ivory stops close around crimson for a thin red band.
        _ = material.moveGradientStopPosition(from: 0, to: 0.45)
        _ = material.moveGradientStopPosition(from: 2, to: 0.55)
        #expect(!material.isUniformGradientRamp)
        let ramp = GradientRamp(material)
        // Outside 0.45…0.55 holds solid ivory; at 0.50 hits crimson.
        #expect(simd_distance(ramp.colour(at: 0.1), material.gradientColours[0]) < 1e-6)
        #expect(simd_distance(ramp.colour(at: 0.5), material.gradientColours[1]) < 1e-6)
        #expect(simd_distance(ramp.colour(at: 0.9), material.gradientColours[2]) < 1e-6)

        // Switching back to Wrap keeps custom stop positions intact.
        material.setGradientClamp(false)
        #expect(abs(material.gradientPositions[0] - 0.45) < 1e-6)
        #expect(abs(material.gradientPositions[2] - 0.55) < 1e-6)

        // Step curve switches sharply at the segment midpoint.
        var stepped = Material()
        stepped.applyGradient([[0.1, 0.1, 0.1], [0.8, 0.2, 0.1]])
        stepped.setGradientClamp(true)
        stepped.gradientCurve = .step
        stepped.setGradientMidpoint(at: 0, to: 0.7)
        let stepRamp = GradientRamp(stepped)
        #expect(simd_distance(stepRamp.colour(at: 0.69), stepped.gradientColours[0]) < 1e-6)
        #expect(simd_distance(stepRamp.colour(at: 0.71), stepped.gradientColours[1]) < 1e-6)

        // Midpoint bias shifts the halfway Oklab blend to `m` on Linear and Smooth curves.
        var biased = stepped
        biased.gradientCurve = .linear
        biased.setGradientMidpoint(at: 0, to: 0.25)
        let midLab = Oklab.fromLinear(GradientRamp(biased).colour(at: 0.25))
        let expectedMid = 0.5 * (Oklab.fromLinear(biased.gradientColours[0]) + Oklab.fromLinear(biased.gradientColours[1]))
        #expect(simd_distance(midLab, expectedMid) < 1e-4)

        // Inserting stops up to 8 works, sampling the ramp cleanly; 9th insert returns nil.
        var growing = Material()
        growing.applyGradientSet(.carmine)
        growing.setGradientClamp(true)
        growing.gradientEmissions[1] = 4.0
        let atQuarterBefore = growing.gradientColour(at: 0.25)
        let insertedIdx = growing.insertGradientStop(at: 0.25)
        #expect(insertedIdx == 1)
        #expect(growing.gradientCount == 4)
        #expect(simd_distance(growing.gradientColours[1], atQuarterBefore) < 1e-5)
        #expect(growing.gradientEmissions[1] > 0)
        for pos in [0.1, 0.35, 0.65, 0.85] {
            #expect(growing.insertGradientStop(at: pos) != nil)
        }
        #expect(growing.gradientCount == 8)
        #expect(growing.insertGradientStop(at: 0.9) == nil)

        // Dragging a stop past a neighbor re-indexes it while keeping its colour and emission paired.
        let movingColour = growing.gradientColours[2]
        let movingEmission = growing.gradientEmissions[2]
        let newIdx = growing.moveGradientStopPosition(from: 2, to: 0.95)
        #expect(newIdx == 6)
        #expect(growing.gradientColours[newIdx] == movingColour)
        #expect(growing.gradientEmissions[newIdx] == movingEmission)

        // Duplicating a tightly spaced stop stays between it and its neighbor, and removing stop 0
        // resets the merged wrap segment midpoint.
        var tight = Material()
        tight.applyGradient([[0.1, 0.2, 0.3], [0.5, 0.5, 0.5], [0.8, 0.7, 0.6]])
        tight.setGradientClamp(true)
        _ = tight.moveGradientStopPosition(from: 0, to: 0.495)
        _ = tight.moveGradientStopPosition(from: 1, to: 0.500)
        _ = tight.moveGradientStopPosition(from: 2, to: 0.505)
        let dupIdx = tight.duplicateGradientStop(at: 1)
        #expect(dupIdx == 2)
        #expect(tight.gradientPositions[2] > 0.500 && tight.gradientPositions[2] < 0.505)

        var wrapRem = Material()
        wrapRem.applyGradientSet(.carmine)
        wrapRem.setGradientMidpoint(at: 2, to: 0.2)
        let removedZero = wrapRem.removeGradientStop(at: 0)
        #expect(removedZero)
        #expect(abs(wrapRem.gradientMidpoints[1] - 0.5) < 1e-6)

        // Uniform Clamp reset keeps Palette clean (`withDefaultPalette` stays Clamp-uniform;
        // `withDefaultColorMapping` returns uniform Clamp positions back to Wrap).
        var clampedDefault = Material()
        clampedDefault.setGradientClamp(true)
        #expect(clampedDefault.withDefaultPalette() == clampedDefault)
        #expect(InspectorStatus.palette(clampedDefault) == nil)
        #expect(clampedDefault.withDefaultColorMapping() == Material())

        // Patching gradientClamp or gradientCount without gradientPositions keeps uniform spacing.
        let patchedClamp = try? ScenePatch.apply(Data(#"{"material":{"gradientClamp":true,"gradientCount":3}}"#.utf8), to: SceneModel())
        #expect(patchedClamp?.material.gradientPositions.prefix(3).elementsEqual([0.0, 0.5, 1.0]) == true)
        #expect(patchedClamp?.material.isUniformGradientRamp == true)

        // Non-finite inputs never trap.
        #expect(GradientRamp(Material()).segment(at: .nan) == (0, 0, 0))
        #expect(GradientRamp(Material()).segment(at: .infinity) == (0, 0, 0))

        // Blending ramps with different counts & custom positions stays Swap-symmetric.
        var a = Material(), b = Material()
        a.applyGradientSet(.carmine)
        a.setGradientClamp(true)
        _ = a.moveGradientStopPosition(from: 0, to: 0.42)
        _ = a.moveGradientStopPosition(from: 2, to: 0.58)
        a.setGradientMidpoint(at: 0, to: 0.3)
        b.applyGradientSet(.kaleido)
        b.setGradientClamp(true)
        b.gradientCurve = .linear
        let ab = Material.blend(a, b, 0.3)
        let ba = Material.blend(b, a, 0.7)
        #expect(ab.gradientCount == 5)
        #expect(ba.gradientCount == 5)
        for i in 0..<5 {
            #expect(simd_distance(ab.gradientColours[i], ba.gradientColours[i]) < 1e-9)
            #expect(abs(ab.gradientPositions[i] - ba.gradientPositions[i]) < 1e-9)
            #expect(abs(ab.gradientMidpoints[i] - ba.gradientMidpoints[i]) < 1e-9)
        }
    }

    /// Midpoint handles cover interior segments in Clamp mode, add the wrap segment in Wrap mode,
    /// and omit collapsed (< 2%) segments so diamonds never pile up.
    @MainActor
    /// A number typed in a stop's editor lands a turn after a click elsewhere on the ramp, and a
    /// typed Position can carry that stop past its neighbors: the stop a button or a drag was
    /// aimed at is then at another index. (Found in review, 2026-12-31: Move Right after typing
    /// Position 50 for the second of five stops moved it left.)
    @Test func aStopIsFollowedWhenTheEditedStopMovesPastIt() {
        // The default ramp: five stops, each its own color, so a stop can be found again.
        let material = Material().clamped()
        let colours = Array(material.gradientColours.prefix(5))
        #expect(material.gradientCount == 5 && Set(colours).count == 5)
        for (from, position) in [(1, 0.5), (1, 0.9), (3, 0.1), (2, 0.45), (4, 0.0)] {
            var moved = material
            let to = moved.moveGradientStopPosition(from: from, to: position)
            for index in 0..<5 {
                let now = GradientRampEditor.index(index, afterEditedStopMovedFrom: from, to: to)
                #expect(moved.gradientColours[now] == colours[index],
                        "stop \(index) after stop \(from) went to \(position)")
            }
        }
        #expect(GradientRampEditor.index(3, afterEditedStopMovedFrom: nil, to: 2) == 3, "no stop was being edited")
        #expect(GradientRampEditor.index(3, afterEditedStopMovedFrom: 2, to: nil) == 3, "the editor closed meanwhile")
    }

    @Test @MainActor func midpointHandlesMatchWrapClampAndSkipCollapsedSegments() {
        var wrap = Material()
        wrap.applyGradientSet(.carmine)  // 3 stops at 0, 1/3, 2/3
        let wrapHandles = GradientRampEditor.midpointHandles(for: wrap)
        #expect(wrapHandles.count == 3)
        #expect(wrapHandles.last?.segmentIndex == 2 && wrapHandles.last?.nextIndex == 0)

        var clamped = wrap
        clamped.setGradientClamp(true)  // 3 stops at 0, 0.5, 1.0
        let clampHandles = GradientRampEditor.midpointHandles(for: clamped)
        #expect(clampHandles.count == 2)
        #expect(abs(clampHandles[0].u - 0.25) < 1e-6)
        #expect(abs(clampHandles[1].u - 0.75) < 1e-6)

        // Two nearly coinciding stops omit their collapsed segment's diamond.
        _ = clamped.moveGradientStopPosition(from: 1, to: 0.005)
        let skipped = GradientRampEditor.midpointHandles(for: clamped)
        #expect(skipped.count == 1 && skipped[0].segmentIndex == 1)
    }

    private func makeFourQuadrantPNG() throws -> Data {
        let size = 32
        var rgba = [UInt8](repeating: 255, count: size * size * 4)
        let quads: [(UInt8, UInt8, UInt8)] = [
            (30, 50, 110),   // deep navy
            (190, 85, 50),   // terracotta
            (75, 145, 115),  // sage
            (225, 210, 180), // warm cream
        ]
        for y in 0..<size {
            for x in 0..<size {
                let q = (y < size / 2 ? 0 : 2) + (x < size / 2 ? 0 : 1)
                let offset = (y * size + x) * 4
                rgba[offset] = quads[q].0
                rgba[offset + 1] = quads[q].1
                rgba[offset + 2] = quads[q].2
                rgba[offset + 3] = 255
            }
        }
        let colorSpace = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: &rgba, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let dest = try #require(CGImageDestinationCreateWithData(data as CFMutableData, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        #expect(CGImageDestinationFinalize(dest))
        return data as Data
    }
}
