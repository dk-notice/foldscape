import Foundation
import simd
import Testing
@testable import Foldscape

/// Contact-sheet hunting for Step 51b's curated 14-preset lineup and museum-specimen morph strips.
/// Opt-in, not a pass/fail test:
///
///     TEST_RUNNER_PRESET_STUDIO_SHEETS=1 scripts/test.sh PresetStudioSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapePresetStudio/`
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["PRESET_STUDIO_SHEETS"] != nil))
struct PresetStudioSheets {
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapePresetStudio")
    static let renderer = ReferenceImageTests.renderer

    // MARK: Shared studio helpers

    /// Shared centered museum-specimen camera so all 6 museum specimens match framing and crossfade cleanly.
    static let specimenCamera = OrbitCamera(target: [0, 0, 0], distance: 5.5, yaw: -126, pitch: 22, fieldOfView: 42)

    /// Applies pure-black or deep-charcoal studio specimen lighting (no bright sky pop during crossfades).
    static func applyStudioLight(
        to scene: inout SceneModel,
        skyBrightness: Double = 0.025,
        skyHorizon: SIMD3<Double> = [0.035, 0.038, 0.045],
        skyZenith: SIMD3<Double> = [0.008, 0.010, 0.014],
        keyAzimuth: Double = 118,
        keyElevation: Double = 32,
        keyBrightness: Double = 3.2,
        keySize: Double = 9,
        keyColour: SIMD3<Double> = [1.0, 0.96, 0.90],
        rimAzimuth: Double = -44,
        rimElevation: Double = 18,
        rimBrightness: Double = 1.0,
        rimSize: Double = 16,
        rimColour: SIMD3<Double> = [0.76, 0.86, 1.0],
        underRimBrightness: Double = 0.0,
        bounces: Int = 4,
        exposure: Double = 1.05,
        vignette: Double = 0.25
    ) {
        scene.lighting.sunAzimuth = keyAzimuth
        scene.lighting.sunElevation = keyElevation
        scene.lighting.sunBrightness = keyBrightness
        scene.lighting.sunSize = keySize
        scene.lighting.sunColour = keyColour
        scene.lighting.sunFollowsCamera = false
        scene.lighting.skyBrightness = skyBrightness
        scene.lighting.skyHorizon = skyHorizon
        scene.lighting.skyZenith = skyZenith
        scene.lighting.haloStrength = 0
        scene.lighting.bounces = bounces
        scene.lighting.fog.isShown = false
        var extras: [Light] = []
        if rimBrightness > 0 {
            extras.append(Light(kind: .directional, azimuth: rimAzimuth, elevation: rimElevation,
                                size: rimSize, brightness: rimBrightness, colour: rimColour, followsCamera: false))
        }
        if underRimBrightness > 0 {
            extras.append(Light(kind: .directional, azimuth: -155, elevation: -22,
                                size: 22, brightness: underRimBrightness, colour: [0.70, 0.80, 0.96], followsCamera: false))
        }
        scene.lighting.lights = extras
        scene.post = Post(exposure: exposure, toneMap: .agx, vignette: vignette)
    }

    static func setGradient(
        _ scene: inout SceneModel,
        source: Material.GradientSource,
        colours: [SIMD3<Double>],
        repeatCount: Double = 1.0,
        offset: Double = 0.0,
        slopeAmount: Double = 0.0,
        emissions: [Double]? = nil,
        finishes: [Finish]? = nil
    ) {
        scene.material.gradientAmount = 1
        scene.material.gradientSource = source
        scene.material.gradientCount = min(max(colours.count, 2), Material.gradientColourCount)
        scene.material.gradientRepeat = repeatCount
        scene.material.gradientOffset = offset
        scene.material.slopeAmount = slopeAmount
        for i in 0..<Material.gradientColourCount {
            let c = colours[min(i, colours.count - 1)]
            scene.material.gradientColours[i] = ScreenColour.linear(c)
        }
        if let emissions {
            for i in 0..<Material.gradientColourCount {
                scene.material.gradientEmissions[i] = i < emissions.count ? emissions[i] : 0
            }
        } else {
            scene.material.gradientEmissions = Array(repeating: 0, count: Material.gradientColourCount)
        }
        if let finishes {
            scene.material.finishPerColour = true
            for i in 0..<Material.gradientColourCount {
                scene.material.gradientFinishes[i] = i < finishes.count ? finishes[i] : .matte
            }
        } else {
            scene.material.finishPerColour = false
        }
    }

    // MARK: 1. New museum-specimen presets (4 rows × 4 candidates, all matched to specimenCamera)

    static func ivoryRadiolarianCandidates() -> [(String, SceneModel)] {
        // A: Icosahedral vertex porous bone radiolarian, sized cleanly inside specimenCamera
        var a = SceneModel()
        a.camera = specimenCamera
        a.fractal.planes = Symmetry.icosahedral.planes
        a.fractal.foldPasses = 5
        a.fractal.planes[0].offset = -0.22
        a.fractal.planes[1].offset = -0.10
        a.fractal.scale = 2.75
        a.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 0.86
        a.fractal.shape = BaseShape(kind: .box, size: 0.30)
        a.fractal.iterations = 13
        applyStudioLight(to: &a, skyBrightness: 0.015, skyHorizon: [0.015, 0.015, 0.02], skyZenith: [0, 0, 0],
                         keyAzimuth: 112, keyElevation: 34, keyBrightness: 3.1, keySize: 8,
                         rimAzimuth: -50, rimElevation: 22, rimBrightness: 0.95, underRimBrightness: 0.35,
                         bounces: 5, exposure: 1.0, vignette: 0.15)
        setGradient(&a, source: .cavity,
                    colours: [[0.36, 0.32, 0.28], [0.76, 0.72, 0.65], [0.95, 0.93, 0.88]],
                    repeatCount: 0.85)
        a.material.roughness = 1.0

        // B: Delicate icosahedral face radiolarian lattice with hollow rosettes
        var b = a
        b.fractal.planes = Symmetry.icosahedral.planes
        b.fractal.planes[0].offset = -0.18
        b.fractal.planes[1].offset = -0.14
        b.fractal.planes[2].offset = -0.05
        b.fractal.centre = Symmetry.icosahedral.centreDirection(.face) * 0.82
        b.fractal.scale = 2.85
        b.fractal.shape = BaseShape(kind: .box, size: 0.26)
        b.fractal.postTransform.rotation = [8, 12, 0]

        // C: Open filigree icosahedral edge radiolarian (delicate chalk web on pure black)
        var c = a
        c.fractal.planes = Symmetry.icosahedral.planes
        c.fractal.planes[0].offset = -0.20
        c.fractal.planes[1].offset = -0.09
        c.fractal.planes[2].offset = -0.04
        c.fractal.centre = Symmetry.icosahedral.centreDirection(.edge) * 0.84
        c.fractal.scale = 2.70
        c.fractal.shape = BaseShape(kind: .bevelledBox, size: 0.28, rounding: 0.05)
        c.fractal.postTransform.rotation = [6, 15, 4]

        // D: Lacy hollow icosahedral vertex with deeper cratered pores (slightly larger scale 2.9)
        var d = a
        d.fractal.planes = Symmetry.icosahedral.planes
        d.fractal.planes[0].offset = -0.24
        d.fractal.planes[1].offset = -0.12
        d.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 0.78
        d.fractal.scale = 2.95
        d.fractal.shape = BaseShape(kind: .box, size: 0.24)
        d.fractal.postTransform.rotation = [10, 8, 5]

        return [("Radiolarian A (Vertex)", a), ("Radiolarian B (Rosette)", b),
                ("Radiolarian C (Filigree)", c), ("Radiolarian D (Lacy)", d)]
    }

    static func obsidianGeodeCandidates() -> [(String, SceneModel)] {
        // Sleek dark volcanic obsidian exterior + blazing molten ember core deep inside hollow craters/vents.
        // Using 5 stops with [ember, deepChar, obsidian, obsidian, obsidian] keeps outer facets jet-dark
        // while deep cavity interiors blaze with bounce light!

        // A: Deep pentagonal-vent obsidian geode (sleek charcoal-obsidian shell + molten core glowing inside vents)
        var a = SceneModel()
        a.camera = specimenCamera
        a.fractal.planes = Symmetry.icosahedral.planes
        a.fractal.foldPasses = 5
        a.fractal.planes[0].offset = -0.14
        a.fractal.planes[1].offset = -0.02
        a.fractal.scale = 2.75
        a.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 1.18
        a.fractal.shape = BaseShape(kind: .box, size: 0.36)
        a.fractal.iterations = 12
        applyStudioLight(to: &a, skyBrightness: 0.02, skyHorizon: [0.035, 0.04, 0.055], skyZenith: [0.008, 0.01, 0.018],
                         keyAzimuth: 115, keyElevation: 32, keyBrightness: 1.7, keySize: 10, keyColour: [0.90, 0.94, 1.0],
                         rimAzimuth: -48, rimElevation: 24, rimBrightness: 1.7, rimSize: 14, rimColour: [0.70, 0.82, 1.0],
                         underRimBrightness: 0.45, bounces: 6, exposure: 1.12, vignette: 0.2)
        setGradient(&a, source: .cavity,
                    colours: [[1.0, 0.38, 0.04], [0.08, 0.06, 0.07], [0.07, 0.075, 0.095], [0.11, 0.12, 0.15], [0.18, 0.19, 0.23]],
                    repeatCount: 1.25,
                    offset: 0.0,
                    emissions: [16.0, 0, 0, 0, 0])
        a.material.roughness = 0.55
        a.material.coat = 0.45
        a.material.coatRoughness = 0.08

        // B: Deeper hollow obsidian craters (offset -0.20/-0.06) with dark shell & concentrated amber vent cores
        var b = a
        b.fractal.planes[0].offset = -0.20
        b.fractal.planes[1].offset = -0.06
        b.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 0.90
        b.fractal.shape = BaseShape(kind: .box, size: 0.32)
        setGradient(&b, source: .cavity,
                    colours: [[1.0, 0.40, 0.05], [0.06, 0.05, 0.06], [0.07, 0.075, 0.095], [0.11, 0.12, 0.15], [0.19, 0.20, 0.24]],
                    repeatCount: 1.35,
                    offset: 0.0,
                    emissions: [18.0, 0, 0, 0, 0])
        b.material.roughness = 0.60
        b.material.coat = 0.40

        // C: Glossy obsidian dodecahedron (offset -0.10) with fiery magma pockets inside the 12 deep chambers
        var c = a
        c.fractal.planes[0].offset = -0.10
        c.fractal.planes[1].offset = 0.0
        c.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 1.32
        c.fractal.shape = BaseShape(kind: .bevelledBox, size: 0.40, rounding: 0.04)
        setGradient(&c, source: .cavity,
                    colours: [[1.0, 0.34, 0.03], [0.22, 0.06, 0.03], [0.07, 0.075, 0.095], [0.11, 0.12, 0.15], [0.18, 0.19, 0.23]],
                    repeatCount: 1.15,
                    offset: 0.0,
                    emissions: [18.0, 1.5, 0, 0, 0])
        c.material.roughness = 0.48
        c.material.coat = 0.55
        c.material.coatRoughness = 0.07

        // D: Volcanic obsidian geode using Crease+ember core (glowing molten fissures inside matte black stone)
        var d = a
        d.fractal.planes[0].offset = -0.16
        d.fractal.planes[1].offset = -0.04
        d.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 1.06
        d.fractal.shape = BaseShape(kind: .box, size: 0.34)
        setGradient(&d, source: .crease,
                    colours: [[1.0, 0.36, 0.04], [0.08, 0.06, 0.07], [0.08, 0.085, 0.105], [0.12, 0.13, 0.16], [0.19, 0.20, 0.24]],
                    repeatCount: 0.95,
                    emissions: [9.0, 0, 0, 0, 0])
        d.material.roughness = 0.72
        d.material.coat = 0.30

        return [("Geode A (Obsidian Vent)", a), ("Geode B (Crater Core)", b),
                ("Geode C (Magma Chambers)", c), ("Geode D (Lava Fissures)", d)]
    }

    static func kintsugiBasaltCandidates() -> [(String, SceneModel)] {
        let goldScreen: SIMD3<Double> = [0.98, 0.74, 0.28]
        let copperScreen: SIMD3<Double> = [0.92, 0.54, 0.34]
        let goldFin = Finish(roughness: 0.16, metal: 1.0)
        let copperFin = Finish(roughness: 0.22, metal: 1.0)

        // Key insight from Round 1: use 5 stops so gold stays RAZOR-SHARP on the crease seams
        // and the basalt stone stays truly matte dark slate! Darker studio backdrop to match specimens.
        var a = SceneModel()
        a.camera = specimenCamera
        a.fractal.planes = Symmetry.octahedral.planes
        a.fractal.foldPasses = 1
        a.fractal.scale = 2.2
        a.fractal.centre = Symmetry.octahedral.centreDirection(.edge) * 1.55
        a.fractal.shape = BaseShape(kind: .bevelledBox, size: 0.58, rounding: 0.06)
        a.fractal.postTransform.rotation = [10, 14, 5]
        applyStudioLight(to: &a, skyBrightness: 0.05, skyHorizon: [0.07, 0.075, 0.09], skyZenith: [0.02, 0.025, 0.035],
                         keyAzimuth: 120, keyElevation: 32, keyBrightness: 3.6, keySize: 12, keyColour: [1.0, 0.96, 0.88],
                         rimAzimuth: -45, rimElevation: 22, rimBrightness: 1.5, rimSize: 18, rimColour: [0.85, 0.90, 1.0],
                         underRimBrightness: 0.45, bounces: 4, exposure: 1.10, vignette: 0.25)
        setGradient(&a, source: .crease,
                    colours: [goldScreen, [0.13, 0.14, 0.16], [0.16, 0.17, 0.20], [0.20, 0.21, 0.24], [0.25, 0.26, 0.30]],
                    repeatCount: 0.72,
                    finishes: [goldFin, .matte, .matte, .matte, .matte])
        a.material.glitterSmoothing = 0.2

        // B: Octahedral cuboctahedron with slightly bolder gold seams (4 stops) on pure dark charcoal
        var b = a
        b.fractal.postTransform.rotation = [12, 18, 6]
        setGradient(&b, source: .crease,
                    colours: [goldScreen, [0.12, 0.13, 0.15], [0.17, 0.18, 0.21], [0.23, 0.24, 0.27]],
                    repeatCount: 0.65,
                    finishes: [goldFin, .matte, .matte, .matte])

        // C: Icosahedral faceted basalt with crisp gold crease veins (5 stops)
        var c = a
        c.fractal.planes = Symmetry.icosahedral.planes
        c.fractal.foldPasses = 5
        c.fractal.scale = 2.65
        c.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 1.62
        c.fractal.shape = BaseShape(kind: .bevelledBox, size: 0.48, rounding: 0.04)
        c.fractal.postTransform.rotation = [8, 14, 4]
        setGradient(&c, source: .crease,
                    colours: [goldScreen, [0.12, 0.13, 0.15], [0.16, 0.17, 0.19], [0.20, 0.21, 0.24], [0.24, 0.25, 0.28]],
                    repeatCount: 0.75,
                    finishes: [goldFin, .matte, .matte, .matte, .matte])

        // D: Octahedral faceted slate with dual gold + burnished copper veins
        var d = a
        d.fractal.centre = Symmetry.octahedral.centreDirection(.truncated) * 1.52
        d.fractal.scale = 2.25
        d.fractal.postTransform.rotation = [14, 16, 8]
        setGradient(&d, source: .crease,
                    colours: [goldScreen, copperScreen, [0.13, 0.14, 0.16], [0.18, 0.19, 0.22], [0.24, 0.25, 0.28]],
                    repeatCount: 0.80,
                    finishes: [goldFin, copperFin, .matte, .matte, .matte])

        return [("Kintsugi A (Oct Sharp)", a), ("Kintsugi B (Oct Bold)", b),
                ("Kintsugi C (Ico Sharp)", c), ("Kintsugi D (Gold+Copper)", d)]
    }

    static func glazedCeladonCandidates() -> [(String, SceneModel)] {
        // Key insight from Round 1: smoother sculpted ceramic lobes (iterations 5–7, generous
        // rounding 0.24–0.32, glitterSmoothing 0) + crisp studio softboxes on dark backdrop
        // make the Step 32 clear coat specular reflections unmistakable!
        var a = SceneModel()
        a.camera = specimenCamera
        a.fractal.planes = Symmetry.icosahedral.planes
        a.fractal.foldPasses = 5
        a.fractal.scale = 2.35
        a.fractal.centre = Symmetry.icosahedral.centreDirection(.edge) * 1.48
        a.fractal.shape = BaseShape(kind: .bevelledBox, size: 0.56, rounding: 0.26)
        a.fractal.postTransform.rotation = [16, 12, 8]
        a.fractal.iterations = 6
        applyStudioLight(to: &a, skyBrightness: 0.04, skyHorizon: [0.07, 0.09, 0.09], skyZenith: [0.02, 0.03, 0.04],
                         keyAzimuth: 108, keyElevation: 38, keyBrightness: 3.8, keySize: 18, keyColour: [1.0, 0.99, 0.96],
                         rimAzimuth: -54, rimElevation: 28, rimBrightness: 2.2, rimSize: 22, rimColour: [0.88, 0.98, 0.95],
                         underRimBrightness: 0.5, bounces: 4, exposure: 1.05, vignette: 0.25)
        setGradient(&a, source: .cavity,
                    colours: [[0.14, 0.30, 0.27], [0.44, 0.64, 0.56], [0.76, 0.87, 0.80]],
                    repeatCount: 0.85)
        a.material.roughness = 0.85
        a.material.coat = 1.0
        a.material.coatRoughness = 0.04
        a.material.glitterSmoothing = 0.0

        // B: Smooth sculpted porcelain lotus (Octahedral truncated, iterations 5, big rounded lobes)
        var b = a
        b.fractal.planes = Symmetry.octahedral.planes
        b.fractal.foldPasses = 1
        b.fractal.scale = 2.05
        b.fractal.centre = Symmetry.octahedral.centreDirection(.truncated) * 1.42
        b.fractal.shape = BaseShape(kind: .bevelledBox, size: 0.64, rounding: 0.28)
        b.fractal.postTransform.rotation = [18, 22, 10]
        b.fractal.iterations = 5
        b.material.coatRoughness = 0.03

        // C: Glossy celadon ceramic vessel with cylinder base shape (curved tubular porcelain folds!)
        var c = a
        c.fractal.planes = Symmetry.icosahedral.planes
        c.fractal.foldPasses = 5
        c.fractal.scale = 2.45
        c.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 1.52
        c.fractal.shape = BaseShape(kind: .cylinder, size: 0.48, thickness: 0.34, rounding: 0.14)
        c.fractal.postTransform.rotation = [14, 18, 8]
        c.fractal.iterations = 6
        setGradient(&c, source: .cavity,
                    colours: [[0.16, 0.32, 0.30], [0.48, 0.68, 0.60], [0.82, 0.90, 0.84]],
                    repeatCount: 0.82)

        // D: Deep imperial jade ring-form glaze (smooth curving rings catch sweeping specular arcs!)
        var d = a
        d.fractal.planes = Symmetry.icosahedral.planes
        d.fractal.foldPasses = 5
        d.fractal.scale = 2.40
        d.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 1.48
        d.fractal.shape = BaseShape(kind: .ring, size: 0.54, thickness: 0.22, rounding: 0.1)
        d.fractal.postTransform.rotation = [12, 16, 6]
        d.fractal.iterations = 6
        setGradient(&d, source: .cavity,
                    colours: [[0.12, 0.28, 0.26], [0.38, 0.62, 0.54], [0.74, 0.86, 0.78]],
                    repeatCount: 0.85)

        return [("Celadon A (Ico Lobes)", a), ("Celadon B (Oct Lotus)", b),
                ("Celadon C (Porcelain)", c), ("Celadon D (Jade Rings)", d)]
    }

    // MARK: 2. New environmental / interior / box+sphere presets (3 rows × 4 candidates)

    static func fossilReliquaryCandidates() -> [(String, SceneModel)] {
        // A: Pulled-back full sculptural carved fossil ossuary (boxFold + sphereFold)
        var a = SceneModel()
        a.camera = OrbitCamera(target: [0, 0, 0], distance: 10.6, yaw: -132, pitch: 20, fieldOfView: 40)
        a.fractal.planes = FoldPlane.mengerStyle
        a.fractal.foldPasses = 1
        a.fractal.boxFold = true
        a.fractal.boxFoldLimit = 1.05
        a.fractal.sphereFold = true
        a.fractal.sphereInnerRadius = 0.45
        a.fractal.sphereOuterRadius = 1.15
        a.fractal.scale = 2.35
        a.fractal.centre = [1.0, 1.0, 1.0]
        a.fractal.shape = BaseShape(kind: .box, size: 0.48)
        a.fractal.postTransform.rotation = [10, 12, 8]
        a.fractal.iterations = 12
        applyStudioLight(to: &a, skyBrightness: 0.05, skyHorizon: [0.09, 0.085, 0.08], skyZenith: [0.02, 0.02, 0.03],
                         keyAzimuth: 108, keyElevation: 28, keyBrightness: 3.1, keySize: 7, keyColour: [1.0, 0.92, 0.78],
                         rimAzimuth: -55, rimElevation: 22, rimBrightness: 0.95, rimColour: [0.78, 0.84, 0.95],
                         bounces: 4, exposure: 1.05, vignette: 0.25)
        setGradient(&a, source: .cavity,
                    colours: [[0.20, 0.15, 0.11], [0.62, 0.54, 0.42], [0.90, 0.86, 0.76]],
                    repeatCount: 0.85)
        a.material.roughness = 0.95

        // B: Compact sculpted bone-and-amber reliquary (slightly higher scale 2.55, framed whole)
        var b = a
        b.camera = OrbitCamera(target: [0, 0, 0], distance: 8.6, yaw: -128, pitch: 18, fieldOfView: 40)
        b.fractal.scale = 2.55
        b.fractal.boxFoldLimit = 1.0
        b.fractal.sphereInnerRadius = 0.48
        b.fractal.sphereOuterRadius = 1.08
        b.fractal.postTransform.rotation = [6, 10, 4]

        // C: Dramatic macro of the carved fossil chambers (intentional close composition)
        var c = a
        c.camera = OrbitCamera(target: [0.2, 0.1, 0], distance: 5.8, yaw: -122, pitch: 16, fieldOfView: 44)
        c.fractal.scale = 2.45
        c.fractal.postTransform.rotation = [8, 18, 10]
        setGradient(&c, source: .cavity,
                    colours: [[0.18, 0.13, 0.09], [0.58, 0.49, 0.36], [0.88, 0.83, 0.72]],
                    repeatCount: 0.82)

        // D: Relic shrine with aged bronze creases & carved ivory-limestone body, framed whole
        var d = a
        d.camera = OrbitCamera(target: [0, 0, 0], distance: 9.6, yaw: -136, pitch: 16, fieldOfView: 40)
        d.fractal.centre = [1.05, 0.85, 0.70]
        d.fractal.scale = 2.30
        d.fractal.postTransform.rotation = [8, 20, 12]
        setGradient(&d, source: .crease,
                    colours: [[0.78, 0.58, 0.30], [0.28, 0.23, 0.18], [0.68, 0.62, 0.52], [0.86, 0.82, 0.72]],
                    repeatCount: 0.78,
                    finishes: [Finish(roughness: 0.30, metal: 0.90), .matte, .matte, .matte])

        return [("Reliquary A (Whole Fossil)", a), ("Reliquary B (Compact)", b),
                ("Reliquary C (Chambers)", c), ("Reliquary D (Bronze Relic)", d)]
    }

    static func tidalMonolithCandidates() async -> [(String, SceneModel)] {
        func withWater(_ base: SceneModel, ripples: Double, pattern: Ground.RipplePattern, rippleSize: Double, sink: Double = 0.15) async -> SceneModel {
            var scene = base
            scene.ground.isShown = true
            scene.ground.shape = .endless
            scene.ground.colour = [0.012, 0.022, 0.032]
            scene.ground.roughness = 0.015
            scene.ground.metal = 0.0
            scene.ground.ripples = ripples
            scene.ground.ripplePattern = pattern
            scene.ground.rippleSize = rippleSize
            if let low = await renderer.lowestPoint(scene: scene) {
                scene.ground.height = low + sink
            }
            return scene
        }

        // Camera at yaw -135 looks toward azimuth +45°! Placing the low sun at azimuth ~20–68°
        // puts a backlit/side-rim sun halo right over the misty horizon, reflecting across the water!
        var a = SceneModel()
        a.fractal.planes = FoldPlane.mengerStyle
        a.fractal.foldPasses = 1
        a.fractal.scale = 2.15
        a.fractal.centre = [0.92, 1.48, 0.68]
        a.fractal.shape = BaseShape(kind: .box, size: 0.85)
        a.fractal.postTransform.rotation = [0, 0, 22]
        a.fractal.postTransform.translation = [0, -0.15, 0]
        a.fractal.iterations = 12
        a.camera = OrbitCamera(target: [0, -0.25, 0], distance: 7.4, yaw: -135, pitch: 7, fieldOfView: 42)
        a.lighting.sunAzimuth = 68
        a.lighting.sunElevation = 7
        a.lighting.sunBrightness = 3.2
        a.lighting.sunSize = 4.5
        a.lighting.sunColour = [1.0, 0.78, 0.50]
        a.lighting.skyBrightness = 0.36
        a.lighting.skyHorizon = [0.56, 0.44, 0.38]
        a.lighting.skyZenith = [0.06, 0.11, 0.20]
        a.lighting.haloStrength = 3.5
        a.lighting.haloSize = 18
        a.lighting.fog = Fog(isShown: true, distance: 36, hug: 0.35)
        a.lighting.lights = [
            Light(kind: .directional, azimuth: -150, elevation: 20, size: 22, brightness: 0.55, colour: [0.68, 0.78, 0.94])
        ]
        setGradient(&a, source: .cavity,
                    colours: [[0.09, 0.10, 0.12], [0.22, 0.24, 0.27], [0.44, 0.44, 0.46]],
                    repeatCount: 0.85)
        a.material.roughness = 0.75
        a.post = Post(exposure: 1.15, toneMap: .agx, vignette: 0.25)
        a = await withWater(a, ripples: 0.045, pattern: .waves, rippleSize: 0.36, sink: 0.18)

        // B: Dramatic backlit sea-stack arch (offset icosahedral) with golden path on choppy water
        var b = a
        b.fractal.planes = Symmetry.icosahedral.planes
        b.fractal.foldPasses = 5
        b.fractal.planes[0].offset = -0.22
        b.fractal.scale = 2.65
        b.fractal.centre = Symmetry.icosahedral.centreDirection(.vertex) * 1.25
        b.fractal.shape = BaseShape(kind: .box, size: 0.46)
        b.fractal.postTransform = FractalTransform()
        b.camera = OrbitCamera(target: [0, -0.35, 0], distance: 7.0, yaw: -126, pitch: 6, fieldOfView: 42)
        b.lighting.sunAzimuth = 62
        b.lighting.sunElevation = 6
        b.lighting.haloStrength = 4.0
        b.lighting.haloSize = 16
        b = await withWater(b, ripples: 0.055, pattern: .choppy, rippleSize: 0.32, sink: 0.28)

        // C: Sculpted cathedral-spire monolith over calm twilight mirror waves (silver-blue dawn)
        var c = a
        c.fractal.centre = [0.85, 1.58, 0.72]
        c.fractal.scale = 2.22
        c.fractal.postTransform.rotation = [4, 14, 18]
        c.camera = OrbitCamera(target: [0, -0.25, 0], distance: 7.6, yaw: -140, pitch: 6, fieldOfView: 40)
        c.lighting.sunAzimuth = 55
        c.lighting.sunElevation = 8
        c.lighting.sunColour = [0.98, 0.88, 0.74]
        c.lighting.skyHorizon = [0.40, 0.46, 0.56]
        c.lighting.skyZenith = [0.05, 0.08, 0.16]
        c.lighting.haloStrength = 3.2
        c.lighting.fog = Fog(isShown: true, distance: 42, hug: 0.4)
        c = await withWater(c, ripples: 0.035, pattern: .waves, rippleSize: 0.42, sink: 0.22)

        // D: Concentric ripple rings around a solid carved basalt sea-monolith at golden hour
        var d = a
        d.fractal.planes = Symmetry.octahedral.planes
        d.fractal.foldPasses = 1
        d.fractal.scale = 2.08
        d.fractal.centre = [0.95, 1.38, 0.72]
        d.fractal.shape = BaseShape(kind: .box, size: 0.82)
        d.fractal.postTransform.rotation = [0, 12, 18]
        d.camera = OrbitCamera(target: [0, -0.25, 0], distance: 7.5, yaw: -135, pitch: 8, fieldOfView: 42)
        d.lighting.sunAzimuth = 56
        d.lighting.sunElevation = 7
        d.lighting.haloStrength = 3.8
        d = await withWater(d, ripples: 0.045, pattern: .rings, rippleSize: 0.48, sink: 0.22)

        return [("Tidal A (Golden Arch)", a), ("Tidal B (Sea Stack)", b),
                ("Tidal C (Silver Spire)", c), ("Tidal D (Ring Tide)", d)]
    }

    static func bioluminescentCavernCandidates() -> [(String, SceneModel)] {
        // True interior emissive chamber framings: camera positioned INSIDE hollow vaulted corridors
        // or looking deep down dramatic subterranean shafts so dark wet rock surrounds the frame
        // and bioluminescent cyan/emerald veins cast real bounce light into the shadowed depths.

        // A: Deep inside Cathedral vault corridor, looking through soaring glowing-vein arches (no exterior sky edge!)
        var a = SceneModel()
        a.fractal.planes = FoldPlane.mengerStyle
        a.fractal.foldPasses = 1
        a.fractal.scale = 2.15
        a.fractal.centre = [1.0, 1.4, 0.6]
        a.fractal.shape = BaseShape(kind: .box, size: 0.92)
        a.fractal.postTransform.rotation = [0, 0, 24]
        a.fractal.postTransform.translation = [0, -0.2, 0]
        a.fractal.iterations = 12
        a.camera = OrbitCamera(target: [0, 0.12, 0], distance: 2.35, yaw: -134, pitch: -14, fieldOfView: 64)
        applyStudioLight(to: &a, skyBrightness: 0.008, skyHorizon: [0.008, 0.02, 0.035], skyZenith: [0, 0.005, 0.015],
                         keyAzimuth: 120, keyElevation: 24, keyBrightness: 0.04, keySize: 12, keyColour: [0.5, 0.8, 1.0],
                         rimBrightness: 0, bounces: 5, exposure: 0.90, vignette: 0.45)
        setGradient(&a, source: .crease,
                    colours: [[0.06, 0.94, 0.96], [0.05, 0.12, 0.17], [0.06, 0.08, 0.11], [0.09, 0.11, 0.15], [0.13, 0.15, 0.19]],
                    repeatCount: 0.95,
                    emissions: [3.6, 0, 0, 0, 0])
        a.material.roughness = 0.50
        a.material.coat = 0.35
        a.material.coatRoughness = 0.12

        // B: Moody dark vaulted cavern nave (darker wet basalt rock, concentrated glowing cyan-emerald ribs)
        var b = a
        b.camera = OrbitCamera(target: [0, 0.14, 0], distance: 2.45, yaw: -130, pitch: -16, fieldOfView: 64)
        b.post.exposure = 0.55
        setGradient(&b, source: .crease,
                    colours: [[0.04, 0.96, 0.86], [0.03, 0.08, 0.12], [0.04, 0.06, 0.09], [0.07, 0.09, 0.13], [0.11, 0.13, 0.18]],
                    repeatCount: 1.05,
                    emissions: [3.2, 0, 0, 0, 0])

        // C: Deep inside Sierpinski Octahedron crystalline chamber — glowing aquamarine interior lattice!
        var c = a
        c.fractal.planes = Symmetry.octahedral.planes
        c.fractal.foldPasses = 1
        c.fractal.scale = 2.0
        c.fractal.centre = Symmetry.octahedral.centreDirection(.face) * 1.732
        c.fractal.shape = BaseShape(kind: .box, size: 0.62)
        c.fractal.postTransform = FractalTransform()
        c.camera = OrbitCamera(target: [0, 0, 0], distance: 1.15, yaw: -126, pitch: 22, fieldOfView: 66)
        c.post.exposure = 0.70
        setGradient(&c, source: .crease,
                    colours: [[0.06, 0.96, 0.84], [0.04, 0.10, 0.15], [0.05, 0.07, 0.11], [0.08, 0.10, 0.14], [0.13, 0.15, 0.20]],
                    repeatCount: 0.95,
                    emissions: [3.8, 0, 0, 0, 0])
        c.material.roughness = 0.60
        c.material.coat = 0.25

        // D: Pitch-black wet cave rock with delicate glowing emerald-cyan bioluminescent veins (high-contrast chiaroscuro)
        var d = c
        d.camera = OrbitCamera(target: [0, 0, 0], distance: 1.35, yaw: -118, pitch: 16, fieldOfView: 64)
        d.post.exposure = -0.15
        setGradient(&d, source: .crease,
                    colours: [[0.06, 0.98, 0.88], [0.02, 0.05, 0.08], [0.03, 0.04, 0.07], [0.05, 0.06, 0.09], [0.08, 0.09, 0.13]],
                    repeatCount: 1.15,
                    emissions: [3.2, 0, 0, 0, 0])
        d.material.roughness = 0.45
        d.material.coat = 0.45
        d.material.coatRoughness = 0.08

        return [("Cavern A (Vault Nave)", a), ("Cavern B (Moody Vault)", b),
                ("Cavern C (Crystal Cave)", c), ("Cavern D (Dark Mycelium)", d)]
    }

    // MARK: 3. Salvaged & restaged presets (5 rows: Original + 3 candidates)

    static func brainCoralRow() throws -> [(String, SceneModel)] {
        let orig = try SceneModel.builtInPreset("Brain Coral")

        // A: Dramatic edge-to-edge macro crop on deep abyssal backdrop, rich calcareous coral
        var a = orig
        a.camera = OrbitCamera(target: [0.15, 0.05, 0.05], distance: 2.35, yaw: -116, pitch: 28, fieldOfView: 44)
        applyStudioLight(to: &a, skyBrightness: 0.04, skyHorizon: [0.06, 0.06, 0.08], skyZenith: [0.01, 0.015, 0.025],
                         keyAzimuth: 140, keyElevation: 26, keyBrightness: 3.2, keySize: 8, keyColour: [1.0, 0.93, 0.85],
                         rimAzimuth: -38, rimElevation: 18, rimBrightness: 0.85, rimColour: [0.76, 0.85, 0.96],
                         bounces: 4, exposure: 1.05, vignette: 0.25)
        setGradient(&a, source: .cavity,
                    colours: [[0.38, 0.10, 0.09], [0.78, 0.40, 0.32], [0.94, 0.80, 0.70]],
                    repeatCount: 0.85)
        a.material.roughness = 1.0

        // B: Full wall-to-wall macro brain coral ridges, bone-ivory crests over deep reef crimson pores
        var b = a
        b.camera = OrbitCamera(target: [0.1, 0.05, 0.0], distance: 2.02, yaw: -132, pitch: 34, fieldOfView: 46)
        setGradient(&b, source: .cavity,
                    colours: [[0.32, 0.08, 0.08], [0.74, 0.36, 0.28], [0.92, 0.76, 0.64], [0.96, 0.90, 0.84]],
                    repeatCount: 0.90)

        // C: Crisp angled reef macro with subtle shallow DOF focused directly on the front ridge
        var c = a
        c.camera = OrbitCamera(target: [0.08, 0.04, 0.0], distance: 2.30, yaw: -108, pitch: 24, fieldOfView: 44)
        c.lens = Lens(aperture: 0.005, focus: 1.25)
        setGradient(&c, source: .cavity,
                    colours: [[0.42, 0.13, 0.10], [0.82, 0.46, 0.34], [0.94, 0.84, 0.72]],
                    repeatCount: 0.88)

        return [("Orig: Coral", orig), ("Brain Coral A", a), ("Brain Coral B", b), ("Brain Coral C", c)]
    }

    static func mossyTangleRow() throws -> [(String, SceneModel)] {
        let orig = try SceneModel.builtInPreset("Mossy Tangle")

        // A: Dark rim-lit macro, rich forest moss & sage lichen on black
        var a = orig
        a.camera = OrbitCamera(target: [0.05, 0.0, 0.0], distance: 1.75, yaw: -98, pitch: 22, fieldOfView: 45)
        applyStudioLight(to: &a, skyBrightness: 0.02, skyHorizon: [0.02, 0.03, 0.025], skyZenith: [0, 0.01, 0.01],
                         keyAzimuth: 145, keyElevation: 28, keyBrightness: 2.6, keySize: 10, keyColour: [0.98, 0.96, 0.86],
                         rimAzimuth: -25, rimElevation: 20, rimBrightness: 2.4, rimSize: 12, rimColour: [0.86, 0.98, 0.74],
                         bounces: 4, exposure: 1.10, vignette: 0.25)
        setGradient(&a, source: .cavity,
                    colours: [[0.08, 0.14, 0.07], [0.32, 0.42, 0.20], [0.74, 0.78, 0.46]],
                    repeatCount: 0.85)
        a.material.roughness = 1.0

        // B: Tighter edge-to-edge macro tangle, deep pine shadow + warm sage-olive sunlit fronds
        var b = a
        b.camera = OrbitCamera(target: [0.05, -0.02, 0.0], distance: 1.48, yaw: -86, pitch: 18, fieldOfView: 48)
        b.lighting.lights[0].colour = [0.98, 0.96, 0.72]
        b.lighting.lights[0].brightness = 2.8
        setGradient(&b, source: .cavity,
                    colours: [[0.07, 0.13, 0.08], [0.28, 0.38, 0.22], [0.62, 0.70, 0.40], [0.88, 0.86, 0.60]],
                    repeatCount: 0.88)

        // C: Dramatic specimen macro with warm amber-gold lichen tips on pure black
        var c = a
        c.camera = OrbitCamera(target: [0.02, 0.0, 0.0], distance: 1.95, yaw: -106, pitch: 24, fieldOfView: 44)
        setGradient(&c, source: .orbit,
                    colours: [[0.10, 0.18, 0.10], [0.36, 0.46, 0.24], [0.76, 0.76, 0.48], [0.86, 0.84, 0.66]],
                    repeatCount: 1.55)

        return [("Orig: Lichen", orig), ("Mossy Tangle A", a), ("Mossy Tangle B", b), ("Mossy Tangle C", c)]
    }

    static func cathedralVaultRow() throws -> [(String, SceneModel)] {
        let orig = try SceneModel.builtInPreset("Cathedral Vault")

        // A: Low dramatic upward angle looking at carved limestone vaulting
        var a = orig
        a.camera = OrbitCamera(target: [0, 0.25, 0], distance: 4.1, yaw: -135, pitch: -14, fieldOfView: 52)
        applyStudioLight(to: &a, skyBrightness: 0.12, skyHorizon: [0.14, 0.16, 0.22], skyZenith: [0.03, 0.05, 0.11],
                         keyAzimuth: 148, keyElevation: 16, keyBrightness: 3.6, keySize: 5, keyColour: [1.0, 0.86, 0.66],
                         rimAzimuth: -45, rimElevation: 28, rimBrightness: 0.7, rimSize: 18, rimColour: [0.68, 0.78, 0.95],
                         bounces: 5, exposure: 1.0, vignette: 0.3)
        setGradient(&a, source: .cavity,
                    colours: [[0.22, 0.19, 0.16], [0.66, 0.60, 0.50], [0.88, 0.84, 0.76]],
                    repeatCount: 0.88)
        a.material.roughness = 0.95

        // B: Monumental low-angle corner view, deep vaulted chasm & warm golden limestone ribs
        var b = a
        b.camera = OrbitCamera(target: [0, 0.35, 0], distance: 3.35, yaw: -124, pitch: -18, fieldOfView: 56)
        b.lighting.sunAzimuth = 132
        b.lighting.sunElevation = 14
        b.lighting.sunBrightness = 3.9
        setGradient(&b, source: .cavity,
                    colours: [[0.18, 0.16, 0.14], [0.60, 0.54, 0.45], [0.88, 0.83, 0.72]],
                    repeatCount: 0.84)

        // C: Soaring dramatic low angle (-24°) with warm sunset raking light against deep indigo sky
        var c = a
        c.camera = OrbitCamera(target: [0, 0.42, 0], distance: 3.55, yaw: -128, pitch: -24, fieldOfView: 58)
        c.lighting.sunAzimuth = 138
        c.lighting.sunElevation = 11
        c.lighting.sunColour = [1.0, 0.80, 0.56]
        c.lighting.skyHorizon = [0.18, 0.18, 0.24]
        c.lighting.skyZenith = [0.02, 0.04, 0.10]
        setGradient(&c, source: .cavity,
                    colours: [[0.20, 0.17, 0.15], [0.64, 0.57, 0.47], [0.90, 0.85, 0.75]],
                    repeatCount: 0.86)

        return [("Orig: Cathedral", orig), ("Cathedral Vault A", a), ("Cathedral Vault B", b), ("Cathedral Vault C", c)]
    }

    static func travertineRow() throws -> [(String, SceneModel)] {
        let orig = try SceneModel.builtInPreset("Travertine")

        // A: Mineral specimen on dark warm charcoal backdrop, authentic porous travertine cream/buff
        var a = orig
        a.camera = OrbitCamera(target: [0, 0, 0], distance: 4.4, yaw: -126, pitch: 22, fieldOfView: 42)
        applyStudioLight(to: &a, skyBrightness: 0.06, skyHorizon: [0.11, 0.10, 0.095], skyZenith: [0.03, 0.03, 0.04],
                         keyAzimuth: 118, keyElevation: 28, keyBrightness: 3.2, keySize: 8, keyColour: [1.0, 0.93, 0.82],
                         rimAzimuth: -48, rimElevation: 18, rimBrightness: 0.85, rimSize: 16, rimColour: [0.80, 0.85, 0.92],
                         bounces: 4, exposure: 1.05, vignette: 0.25)
        setGradient(&a, source: .cavity,
                    colours: [[0.32, 0.23, 0.15], [0.74, 0.63, 0.47], [0.93, 0.88, 0.78]],
                    repeatCount: 0.88)
        a.material.roughness = 1.0

        // B: Pure black mineral specimen study of porous travertine clusters
        var b = a
        b.camera = OrbitCamera(target: [0, 0, 0], distance: 4.1, yaw: -116, pitch: 20, fieldOfView: 42)
        b.lighting.skyBrightness = 0.015
        b.lighting.skyHorizon = [0.015, 0.015, 0.015]
        b.lighting.skyZenith = [0, 0, 0]
        setGradient(&b, source: .cavity,
                    colours: [[0.30, 0.21, 0.13], [0.70, 0.59, 0.43], [0.92, 0.87, 0.76]],
                    repeatCount: 0.86)

        // C: Warm honey-limestone travertine on soft gallery cyclorama vignette
        var c = a
        c.camera = OrbitCamera(target: [0, 0, 0], distance: 4.3, yaw: -134, pitch: 24, fieldOfView: 42)
        c.lighting.skyBrightness = 0.14
        c.lighting.skyHorizon = [0.20, 0.19, 0.17]
        c.lighting.skyZenith = [0.08, 0.08, 0.09]
        c.post.vignette = 0.55
        setGradient(&c, source: .cavity,
                    colours: [[0.36, 0.25, 0.16], [0.78, 0.65, 0.46], [0.94, 0.89, 0.79]],
                    repeatCount: 0.88)

        return [("Orig: Sierp. Ico", orig), ("Travertine A", a), ("Travertine B (Black)", b), ("Travertine C (Vignette)", c)]
    }

    static func redrockStrataRow() throws -> [(String, SceneModel)] {
        let orig = try SceneModel.builtInPreset("Redrock Strata")

        // A: Real ochre / terracotta / iron-oxide strata, raking canyon sun
        var a = orig
        a.camera = OrbitCamera(target: [0, 0, 0], distance: 2.35, yaw: -126, pitch: 22, fieldOfView: 44)
        a.lighting.sunAzimuth = 142
        a.lighting.sunElevation = 18
        a.lighting.sunBrightness = 3.2
        a.lighting.sunSize = 6
        a.lighting.sunColour = [1.0, 0.86, 0.68]
        a.lighting.skyBrightness = 0.24
        a.lighting.skyHorizon = [0.46, 0.36, 0.30]
        a.lighting.skyZenith = [0.14, 0.20, 0.32]
        a.lighting.bounces = 4
        a.lighting.lights = []
        setGradient(&a, source: .orbit,
                    colours: [[0.34, 0.13, 0.07], [0.68, 0.28, 0.14], [0.84, 0.52, 0.26], [0.90, 0.74, 0.50]],
                    repeatCount: 2.2)
        a.material.roughness = 1.0
        a.post = Post(exposure: 1.05, toneMap: .agx, vignette: 0.2)

        // B: Deeper burnt-terracotta Utah slot-canyon strata (fixed camera distance so no wall clip!)
        var b = a
        b.camera = OrbitCamera(target: [0, 0, 0], distance: 2.45, yaw: -116, pitch: 18, fieldOfView: 45)
        b.lighting.sunAzimuth = 154
        b.lighting.sunElevation = 14
        setGradient(&b, source: .orbit,
                    colours: [[0.28, 0.09, 0.05], [0.62, 0.22, 0.10], [0.80, 0.44, 0.20], [0.88, 0.68, 0.44]],
                    repeatCount: 2.8)

        // C: Wide fluted mesa cliff & terraces, golden hour ochre-sienna sedimentary strata
        var c = a
        c.camera = OrbitCamera(target: [0, 0, 0], distance: 2.65, yaw: -132, pitch: 20, fieldOfView: 44)
        c.lighting.sunAzimuth = 150
        c.lighting.sunElevation = 13
        setGradient(&c, source: .orbit,
                    colours: [[0.32, 0.12, 0.07], [0.72, 0.30, 0.14], [0.86, 0.58, 0.32], [0.74, 0.38, 0.18], [0.92, 0.80, 0.60]],
                    repeatCount: 3.4)

        return [("Orig: Sandstone", orig), ("Redrock A (Canyon)", a), ("Redrock B (Deep Ochre)", b), ("Redrock C (Mesa)", c)]
    }

    // MARK: 4. Refined geometric anchors (2 rows: Original + 3 candidates)

    static func fractalDodecahedronRow() throws -> [(String, SceneModel)] {
        let orig = try SceneModel.builtInPreset("Fractal Dodecahedron")

        // A: Warm stoneware ceramic (terracotta clay, warm cream, charcoal crevices) on deep charcoal studio backdrop
        var a = orig
        a.camera = specimenCamera
        applyStudioLight(to: &a, skyBrightness: 0.05, skyHorizon: [0.08, 0.08, 0.095], skyZenith: [0.025, 0.028, 0.038],
                         keyAzimuth: 118, keyElevation: 32, keyBrightness: 3.2, keySize: 9, keyColour: [1.0, 0.96, 0.90],
                         rimAzimuth: -44, rimElevation: 20, rimBrightness: 1.05, rimSize: 16, rimColour: [0.78, 0.86, 0.98],
                         underRimBrightness: 0.35, bounces: 4, exposure: 1.05, vignette: 0.25)
        setGradient(&a, source: .cavity,
                    colours: [[0.20, 0.18, 0.19], [0.72, 0.38, 0.24], [0.86, 0.68, 0.52], [0.92, 0.88, 0.80]],
                    repeatCount: 0.90)
        a.material.roughness = 0.92

        // B: Restrained porcelain & slate-celadon ceramic on deep charcoal studio backdrop
        var b = a
        setGradient(&b, source: .orbit,
                    colours: [[0.20, 0.24, 0.28], [0.50, 0.58, 0.56], [0.88, 0.84, 0.76], [0.74, 0.46, 0.32]],
                    repeatCount: 1.45)

        // C: Museum limestone & warm ochre-basalt specimen on near-black studio backdrop
        var c = a
        c.lighting.skyBrightness = 0.025
        c.lighting.skyHorizon = [0.04, 0.04, 0.05]
        c.lighting.skyZenith = [0.01, 0.01, 0.015]
        setGradient(&c, source: .cavity,
                    colours: [[0.18, 0.17, 0.19], [0.68, 0.50, 0.34], [0.90, 0.86, 0.78]],
                    repeatCount: 0.88)

        return [("Orig: Dodecahedron", orig), ("Dodeca A (Stoneware)", a), ("Dodeca B (Ceramic)", b), ("Dodeca C (Limestone)", c)]
    }

    static func sierpinskiOctahedronRow() throws -> [(String, SceneModel)] {
        let orig = try SceneModel.builtInPreset("Sierpinski Octahedron")

        // A: Pure black specimen lighting + subtle underside rim so full diamond silhouette reads cleanly!
        var a = orig
        a.camera = specimenCamera
        a.fractal.centre = Symmetry.octahedral.centreDirection(.face) * 1.80
        applyStudioLight(to: &a, skyBrightness: 0.012, skyHorizon: [0.012, 0.012, 0.016], skyZenith: [0, 0, 0],
                         keyAzimuth: 115, keyElevation: 30, keyBrightness: 3.4, keySize: 8, keyColour: [1.0, 0.96, 0.90],
                         rimAzimuth: -48, rimElevation: 20, rimBrightness: 1.15, rimSize: 14, rimColour: [0.74, 0.84, 1.0],
                         underRimBrightness: 0.65, bounces: 4, exposure: 1.02, vignette: 0.15)
        setGradient(&a, source: .cavity,
                    colours: [[0.24, 0.27, 0.32], [0.68, 0.65, 0.60], [0.92, 0.90, 0.85]],
                    repeatCount: 0.85)
        a.material.roughness = 0.95

        // B: Dual-tone mineral (warm terracotta-bronze & cool slate) on pure black with underside rim
        var b = a
        b.material.gradientAmount = 0
        b.material.foldAmount = 0.75
        b.material.foldBlend = 0.15
        b.material.foldDetail = 0.1
        b.material.slopeAmount = 0.12
        b.material.dark = ScreenColour.linear([0.22, 0.24, 0.28])
        b.material.light = ScreenColour.linear([0.84, 0.80, 0.74])
        b.material.planeColours[0] = ScreenColour.linear([0.76, 0.44, 0.28])
        b.material.planeColours[1] = ScreenColour.linear([0.84, 0.68, 0.48])
        b.material.planeColours[2] = ScreenColour.linear([0.40, 0.46, 0.54])
        b.material.planeColours[3] = ScreenColour.linear([0.34, 0.40, 0.48])
        b.material.planeColours[4] = ScreenColour.linear([0.88, 0.84, 0.76])
        b.material.planeColours[5] = ScreenColour.linear([0.60, 0.32, 0.20])

        // C: Crisp alabaster-chalk & warm sienna interior lattice on pure black
        var c = a
        setGradient(&c, source: .cavity,
                    colours: [[0.58, 0.36, 0.22], [0.62, 0.60, 0.58], [0.92, 0.90, 0.87]],
                    repeatCount: 0.84)

        return [("Orig: Octahedron", orig), ("Octa A (Alabaster)", a), ("Octa B (Dual Mineral)", b), ("Octa C (Ochre Core)", c)]
    }

    // MARK: Tests that render the contact sheets

    @Test func renderNewSpecimenSheets() throws {
        let rows = [
            Self.ivoryRadiolarianCandidates(),
            Self.obsidianGeodeCandidates(),
            Self.kintsugiBasaltCandidates(),
            Self.glazedCeladonCandidates(),
        ]
        let grid = TileGrid(columns: 4, rows: rows.count, tileWidth: 320, tileHeight: 200)
        for (r, row) in rows.enumerated() {
            for (c, (caption, scene)) in row.enumerated() {
                grid.render(scene.clamped(), samples: 64, caption: caption, column: c, row: r)
            }
        }
        try grid.write("01-new-specimens", into: Self.output)
        print("PRESET STUDIO SHEETS: \(Self.output.path)")
    }

    @Test func renderNewEnvironmentSheets() async throws {
        let rows = [
            Self.fossilReliquaryCandidates(),
            await Self.tidalMonolithCandidates(),
            Self.bioluminescentCavernCandidates(),
        ]
        let grid = TileGrid(columns: 4, rows: rows.count, tileWidth: 320, tileHeight: 200)
        for (r, row) in rows.enumerated() {
            for (c, (caption, scene)) in row.enumerated() {
                grid.render(scene.clamped(), samples: 64, caption: caption, column: c, row: r)
            }
        }
        try grid.write("02-new-environments", into: Self.output)
    }

    @Test func renderSalvagedSheets() throws {
        let rows = [
            try Self.brainCoralRow(),
            try Self.mossyTangleRow(),
            try Self.cathedralVaultRow(),
            try Self.travertineRow(),
            try Self.redrockStrataRow(),
        ]
        let grid = TileGrid(columns: 4, rows: rows.count, tileWidth: 320, tileHeight: 200)
        for (r, row) in rows.enumerated() {
            for (c, (caption, scene)) in row.enumerated() {
                grid.render(scene.clamped(), samples: 64, caption: caption, column: c, row: r)
            }
        }
        try grid.write("03-salvaged-restaged", into: Self.output)
    }

    @Test func renderRefinedAnchorsAndMorphStrips() throws {
        let anchorRows = [
            try Self.fractalDodecahedronRow(),
            try Self.sierpinskiOctahedronRow(),
        ]
        let anchorGrid = TileGrid(columns: 4, rows: anchorRows.count, tileWidth: 320, tileHeight: 200)
        for (r, row) in anchorRows.enumerated() {
            for (c, (caption, scene)) in row.enumerated() {
                anchorGrid.render(scene.clamped(), samples: 64, caption: caption, column: c, row: r)
            }
        }
        try anchorGrid.write("04-refined-anchors", into: Self.output)

        // Museum-specimen 0-100% morph strips across the 6 centered studio specimens (owner-approved picks)
        let dodeca = try Self.fractalDodecahedronRow()[1].1     // Dodeca A (Stoneware)
        let octa = try Self.sierpinskiOctahedronRow()[1].1      // Octa A (Alabaster)
        let radio = Self.ivoryRadiolarianCandidates()[1].1      // Radiolarian B (Rosette)
        let geode = Self.obsidianGeodeCandidates()[1].1         // Geode B (Crater Core)
        let kintsugi = Self.kintsugiBasaltCandidates()[0].1     // Kintsugi A (Oct Sharp)
        let celadon = Self.glazedCeladonCandidates()[0].1       // Celadon A (Ico Lobes)

        let pairs: [(String, SceneModel, SceneModel)] = [
            ("Dodecahedron → Octahedron", dodeca, octa),
            ("Dodecahedron → Radiolarian", dodeca, radio),
            ("Radiolarian → Obsidian Geode", radio, geode),
            ("Obsidian Geode → Kintsugi", geode, kintsugi),
            ("Kintsugi → Glazed Celadon", kintsugi, celadon),
            ("Glazed Celadon → Octahedron", celadon, octa),
        ]
        let amounts = [0.0, 0.25, 0.5, 0.75, 1.0]
        let morphGrid = TileGrid(columns: amounts.count, rows: pairs.count, tileWidth: 240, tileHeight: 150)
        for (r, (title, a, b)) in pairs.enumerated() {
            for (c, amount) in amounts.enumerated() {
                let mixed = Mixer(b: Mixer.Channel(name: "B", from: b), amount: amount).applied(to: a)
                let caption = c == 0 ? "\(title) (0%)" : "\(Int(amount * 100))%"
                morphGrid.render(mixed.clamped(), samples: 48, caption: caption, column: c, row: r)
            }
        }
        try morphGrid.write("05-specimen-morphs", into: Self.output)
    }
}
