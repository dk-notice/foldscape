import simd
import Testing
@testable import Foldscape

/// The gradient colouring's model side (step 13b): the ramp, the named sets, blending.
@Suite(.tags(.model))
struct GradientTests {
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
        #expect(Array(material.gradientColours.suffix(2)) == Array(Material.defaultGradientColours.suffix(2)))
    }

    @Test func fromPlanesUsesThePlanesInUse() {
        var material = Material()
        material.applyPlaneColoursToGradient(planeCount: 3)
        #expect(material.gradientCount == 3)
        #expect(Array(material.gradientColours.prefix(3)) == Array(Material.defaultPlaneColours.prefix(3)))
        material.applyPlaneColoursToGradient(planeCount: 7)
        #expect(material.gradientCount == 5)
        material.applyPlaneColoursToGradient(planeCount: 1)
        #expect(material.gradientCount == 2)
        #expect(material.gradientColours[1] == material.light)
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

    /// Planes ↔ gradient crossfades; the colours blend one by one; the count rounds.
    @Test func blendCrossfadesTheTwoColourings() {
        var a = Material(), b = Material()
        a.gradientAmount = 0
        a.applyGradient(GradientSet.earth.colours)
        b.gradientAmount = 1
        b.applyGradient(GradientSet.kaleido.colours)
        b.gradientOffset = 1
        let mix = Material.blend(a, b, 0.25)
        #expect(mix.gradientAmount == 0.25)
        #expect(mix.gradientCount == 5)  // the shorter ramp is resampled at five steps
        #expect(mix.gradientOffset == 0.25)  // straight, so a key from 0 to 1 runs a whole loop
        #expect(simd_distance(mix.gradientColours[0], Blend.vector(a.gradientColours[0], b.gradientColours[0], 0.25)) < 1e-6)
        a.gradientAmount = 1
        #expect(Material.blend(a, b, 0.5).gradientAmount == 1)
    }
}
