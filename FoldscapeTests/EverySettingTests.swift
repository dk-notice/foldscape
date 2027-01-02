import Foundation
import Testing
@testable import Foldscape

/// No setting may be silently lost (step 27d). A scene is rebuilt or copied in several places:
/// loading, clamping, blending (timeline and mixer), undo and Swap A and B. Every field has a
/// default, so a new one left out of any of them would compile and quietly reset.
///
/// These tests don't list the settings. They read them from the scene's saved form (its JSON), so
/// a setting added to the model is checked the day it is added, and the failure says what to do:
/// 1. give it a value in `changed` (and in `other`, where the blend needs both ends);
/// 2. it must then survive a save and load, clamping, undo and Swap, and move with a blend.
@Suite(.tags(.model))
nonisolated struct EverySettingTests {
    // MARK: The two scenes

    /// Every setting changed from its default, all inside the allowed ranges.
    static let changed: SceneModel = {
        var scene = SceneModelTests.edited
        scene.fractal.iterations = 7
        scene.fractal.planes = [
            FoldPlane(normal: [0, 1, 0], offset: 0.2),
            FoldPlane(normal: [0.6, 0, 0.8], offset: -0.15),
            FoldPlane(normal: [0, -0.8, 0.6], offset: 0.35),
            FoldPlane(normal: [0.8, 0.6, 0], offset: -0.25),
        ]
        scene.fractal.foldPasses = 2
        scene.fractal.rotateBetweenFolds = [18, -24, 12]
        scene.fractal.midFoldSplit = 2
        scene.fractal.mengerFold = true
        scene.fractal.mengerOffset = 0.35
        scene.fractal.boxFold = true
        scene.fractal.boxFoldLimit = 0.8
        scene.fractal.sphereFold = true
        scene.fractal.sphereInnerRadius = 0.3
        scene.fractal.sphereOuterRadius = 1.3
        scene.fractal.foldSmoothness = 0.15
        scene.fractal.cutout = Cutout(kind: .slice, azimuth: 35, elevation: -20, offset: 0.4,
                                      center: [0.3, -0.4, 0.5], radius: 0.8)
        scene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 45, sliceW: 0.3, centreW: 0.85,
                                        xw: 25, yw: -40, zw: 75)
        scene.fractal.schedule = IterationSchedule(isEnabled: true, startIteration: 4, fold: .octahedral,
                                                   scale: 2.2, centre: [0.8, -0.4, 1.2],
                                                   mengerFold: true, boxFold: true, sphereFold: true)
        scene.fractal.warp = SpaceWarp(inversionEnabled: true, inversionCenter: [0.4, -1.5, 0.3],
                                       inversionRadius: 2.6, twist: 35, bend: -20, warpAxis: .x,
                                       repeatMode: .mirror, repeatX: false, repeatY: true, repeatZ: false,
                                       repeatSpacing: [5.5, 3.2, 6.1], maxMarchDistance: 95)
        scene.lighting.sunFollowsCamera = true
        scene.lighting.sunIsOn = false
        scene.lighting.skyIsOn = false
        scene.lighting.emissiveIsOn = false
        scene.lighting.separateBackground = true
        scene.lighting.backgroundBrightness = 0.8
        scene.lighting.backgroundHorizon = [0.2, 0.3, 0.5]
        scene.lighting.backgroundZenith = [0.1, 0.15, 0.25]
        scene.lighting.backgroundRadial = 0.75
        scene.lighting.backgroundRadialSize = 0.8
        scene.lighting.skyBelowAmount = 0.6
        scene.lighting.skyBelow = [0.05, 0.1, 0.02]
        scene.lighting.emissiveMultiplier = 2.5
        scene.lighting.lights = [
            Light(kind: .headlight, azimuth: 20, elevation: 10, size: 3, brightness: 0.7, colour: [1, 0.8, 0.6],
                  followsCamera: true, beamWidth: 80, beamEdge: 0.2, falloff: 0.3, distanceAhead: 0.4,
                  localDistance: 5.5, localRadius: 0.8, referenceDistance: 0.7, aimOffset: [0.3, -0.2, 0.5]),
            Light(kind: .directional, azimuth: -100, elevation: 50, size: 8, brightness: 2, colour: [0.5, 0.7, 1],
                  beamWidth: 120, beamEdge: 0.9, falloff: 0.6, distanceAhead: 0.7,
                  localDistance: 2.2, localRadius: 0.1, referenceDistance: 1.4, aimOffset: [-0.6, 0.1, 0.2]),
            Light(kind: .local, azimuth: 65, elevation: -15, size: 12, brightness: 3.1, colour: [1, 0.6, 0.4],
                  followsCamera: true, beamWidth: 90, beamEdge: 0.3, falloff: 0.8, distanceAhead: 0.5,
                  localDistance: 4.8, localRadius: 0.65, referenceDistance: 2.6, aimOffset: [0.4, 0.7, -0.3]),
        ]
        for index in scene.lighting.lights.indices { scene.lighting.lights[index].isOn = false }
        scene.material.slopeAmount = 0.2
        scene.material.slopeAngle = 35
        scene.material.gradientSource = .crease
        scene.material.gradientSourceMorph = Material.GradientSourceMorph(source: .cavity, amount: 0.3)
        scene.material.gradientClamp = true
        scene.material.gradientMin = 0.2
        scene.material.gradientMax = 0.75
        scene.material.roughness = 0.3
        scene.material.metal = 0.8
        scene.material.glitterSmoothing = 0.6
        scene.material.coat = 0.7
        scene.material.coatRoughness = 0.35
        scene.material.gradientEmissions = (1...Material.gradientColourCount).map { Double($0) * 0.7 }
        scene.material.cutFace = CutFace(isEnabled: true, amount: 0.75, colour: [0.3, 0.7, 0.5],
                                         colourAmount: 0.6, roughness: 0.4, metal: 0.8, coat: 0.5, emission: 2.5)
        scene.material.roughnessDriver = MaterialDriver(source: .curvature, rangeMin: 0.2, rangeMax: 0.8, low: 0.9, high: 0.1)
        scene.material.metalDriver = MaterialDriver(source: .crease, rangeMin: 0.1, rangeMax: 0.7, low: 0.2, high: 0.9)
        scene.material.coatDriver = MaterialDriver(source: .cavity, rangeMin: 0.15, rangeMax: 0.85, low: 0.1, high: 0.8)
        scene.material.emissionDriver = MaterialDriver(source: .radial, rangeMin: 0.3, rangeMax: 0.9, low: 0.5, high: 4.5)
        scene.material.emissionDriverColour = [0.2, 0.8, 0.9]
        scene.material.mask = MaterialMask(source: .strata, position: 0.6, width: 0.3, feather: 0.1, roughness: 0.25,
                                           metal: 0.7, coat: 0.45, bump: 0.3, tint: [0.7, 0.5, 0.2], tintAmount: 0.8)
        scene.material.bump = 0.65
        scene.material.bumpSize = 0.14
        scene.material.bumpPattern = .pores
        scene.material.sheen = 0.75
        scene.material.sheenRoughness = 0.3
        scene.material.sheenColour = [0.8, 0.7, 0.9]
        scene.material.translucency = 0.8
        scene.material.translucencyDepth = 0.28
        scene.material.translucencyColour = [0.4, 0.9, 0.5]
        scene.material.transmission = 0.75
        scene.material.ior = 1.85
        scene.material.absorptionDepth = 1.2
        scene.material.subsurface = 0.6
        scene.material.subsurfaceDepth = 0.35
        scene.material.subsurfaceColour = [0.3, 0.85, 0.65]
        scene.material.subsurfaceAnisotropy = 0.7
        scene.ground.rippleAngle = 45
        scene.ground.edgeFade = 0.4
        scene.ground.ripplePhase = 2.5
        scene.lens.bokehBlades = 6
        scene.lens.bokehRotation = 25
        scene.post.toneMap = .filmic
        scene.post.bloom = 0.4
        scene.post.bloomThreshold = 1.6
        scene.post.bloomRadius = 0.7
        scene.post.depthAberration = 0.015
        scene.post.lensDistortion = 0.2
        scene.post.grade.red = .init(lift: 0.03, gamma: 1.2, gain: 1.03)
        scene.post.grade.green = .init(lift: -0.02, gamma: 0.95, gain: 1.1)
        scene.post.grade.blue = .init(lift: -0.01, gamma: 0.9, gain: 0.95)
        scene.post.curve = ToneCurveSpline(
            all: .init(blacks: 0.04, shadows: 0.22, midtones: 0.56, highlights: 0.80, whites: 0.96),
            red: .init(blacks: 0.02, shadows: 0.28, midtones: 0.53, highlights: 0.78, whites: 0.98),
            green: .init(blacks: 0.01, shadows: 0.24, midtones: 0.48, highlights: 0.73, whites: 0.97),
            blue: .init(blacks: 0.03, shadows: 0.21, midtones: 0.46, highlights: 0.72, whites: 0.95)
        )
        return scene
    }()

    /// The other end of a blend: the default scene, with whatever a blend needs at both ends to
    /// blend its settings at all (a ground and fog that are shown; extra lights of the same
    /// kinds as `changed`'s). Every setting differs from `changed` (a test checks) except
    /// `sameAtBothEnds`.
    static let other: SceneModel = {
        var scene = SceneModel()
        scene.fractal.cutout = Cutout(kind: .slice, azimuth: -70, elevation: 15, offset: -0.25,
                                      center: [-0.2, 0.6, -0.3], radius: 1.4)
        scene.fractal.slice4D = Slice4D(isEnabled: true, foldAngle: 135, sliceW: -0.25, centreW: 1.25,
                                        xw: 110, yw: 55, zw: -30)
        scene.fractal.schedule = IterationSchedule(isEnabled: true, startIteration: 2, fold: .tetrahedral,
                                                   scale: 1.7, centre: [-0.6, 1.1, 0.3],
                                                   mengerFold: false, boxFold: false, sphereFold: false)
        scene.fractal.warp = SpaceWarp(inversionEnabled: true, inversionCenter: [-0.3, -2.4, 0.5],
                                       inversionRadius: 1.7, twist: -25, bend: 15, warpAxis: .z,
                                       repeatMode: .mirror, repeatX: true, repeatY: false, repeatZ: true,
                                       repeatSpacing: [3.8, 4.6, 4.2], maxMarchDistance: 45)
        scene.lighting.separateBackground = true
        scene.lighting.backgroundBrightness = 0.25
        scene.lighting.backgroundHorizon = [0.6, 0.4, 0.2]
        scene.lighting.backgroundZenith = [0.3, 0.2, 0.4]
        scene.lighting.backgroundRadial = 0.25
        scene.lighting.backgroundRadialSize = 0.3
        scene.lighting.skyBelowAmount = 0.9
        scene.lighting.skyBelow = [0.2, 0.15, 0.1]
        scene.lighting.lights = [
            Light(kind: .headlight, azimuth: -60, elevation: 40, size: 1, brightness: 1.5, colour: [0.9, 1, 0.7],
                  beamWidth: 40, beamEdge: 0.7, falloff: 0.8, distanceAhead: 0.2,
                  localDistance: 1.8, localRadius: 0.15, referenceDistance: 3.2, aimOffset: [-0.1, 0.5, 0.9]),
            Light(kind: .directional, azimuth: 150, elevation: -20, size: 2, brightness: 0.5, colour: [1, 0.6, 0.9],
                  followsCamera: true, beamWidth: 30, beamEdge: 0.4, falloff: 0.1, distanceAhead: 0.9,
                  localDistance: 6.4, localRadius: 1.1, referenceDistance: 0.9, aimOffset: [0.8, -0.4, 0.15]),
            Light(kind: .local, azimuth: -40, elevation: 30, size: 5, brightness: 1.2, colour: [0.4, 0.9, 1],
                  beamWidth: 160, beamEdge: 0.8, falloff: 0.2, distanceAhead: 0.15,
                  localDistance: 1.9, localRadius: 0.05, referenceDistance: 0.45, aimOffset: [-0.25, -0.6, 0.35]),
        ]
        // Switched off like `changed`'s, and the sun too: a light on at one end only keeps the
        // lit end's settings and fades (`Light.blend`), so its settings would not blend.
        scene.lighting.sunIsOn = false
        scene.lighting.skyIsOn = false
        scene.lighting.emissiveIsOn = false
        for index in scene.lighting.lights.indices { scene.lighting.lights[index].isOn = false }
        scene.lighting.fog = Fog(isShown: true, distance: 25, hug: 0.5, amount: 0.9, scatter: 0.35, anisotropy: -0.2,
                                 tintAmount: 0.7, tint: [0.9, 0.6, 0.3], tintBrightness: 1.4, start: 0.8)
        scene.ground = Ground(isShown: true, height: -0.5, colour: [0.6, 0.5, 0.2], roughness: 0.9, metal: 0.1, shape: .endless, radius: 2,
                              amount: 0.5, ripples: 0.05, rippleSize: 0.2, ripplePattern: .waves,
                              rippleAngle: -30, ripplePhase: 0.5)
        scene.ground.edgeFade = 0.15
        scene.material.cutFace = CutFace(isEnabled: true, amount: 0.4, colour: [0.8, 0.2, 0.4],
                                         colourAmount: 0.25, roughness: 0.7, metal: 0.2, coat: 0.9, emission: 1.0)
        scene.material.roughnessDriver = MaterialDriver(source: .strata, rangeMin: 0.05, rangeMax: 0.95, low: 0.6, high: 0.2)
        scene.material.metalDriver = MaterialDriver(source: .rim, rangeMin: 0.25, rangeMax: 0.9, low: 0.05, high: 0.7)
        scene.material.coatDriver = MaterialDriver(source: .veining, rangeMin: 0.3, rangeMax: 0.7, low: 0.25, high: 0.6)
        scene.material.emissionDriver = MaterialDriver(source: .orbit, rangeMin: 0.1, rangeMax: 0.6, low: 0.2, high: 2.0)
        scene.material.emissionDriverColour = [0.9, 0.3, 0.2]
        scene.material.mask = MaterialMask(source: .rim, position: 0.35, width: 0.5, feather: 0.2, roughness: 0.55,
                                           metal: 0.4, coat: 0.15, bump: 0.9, tint: [0.2, 0.3, 0.8], tintAmount: 0.3)
        scene.material.bump = 0.25
        scene.material.bumpSize = 0.05
        scene.material.bumpPattern = .strata
        scene.material.sheen = 0.35
        scene.material.sheenRoughness = 0.75
        scene.material.sheenColour = [0.6, 0.8, 0.5]
        scene.material.translucency = 0.3
        scene.material.translucencyDepth = 0.07
        scene.material.translucencyColour = [0.9, 0.4, 0.3]
        scene.material.transmission = 0.25
        scene.material.ior = 1.33
        scene.material.absorptionDepth = 0.25
        scene.material.subsurface = 0.2
        scene.material.subsurfaceDepth = 0.08
        scene.material.subsurfaceColour = [0.9, 0.5, 0.4]
        scene.material.subsurfaceAnisotropy = 0.3
        return scene
    }()

    /// `changed` as the blend's far end: with `other`'s kind of base shape, because two different
    /// kinds don't blend their settings, they morph (`MixerTests.differentKindsMorph`).
    static let blendEnd: SceneModel = {
        var scene = changed
        scene.fractal.shape.kind = other.fractal.shape.kind
        return scene
    }()

    /// A mixer towards `changed` with every setting of its own changed too (step 39's weights).
    static let changedMixer: Mixer = {
        var mixer = Mixer(b: .init(name: "B", from: changed), amount: 0.5)
        mixer.weights = Mixer.Weights()
        mixer.weights.shape = 0.2
        mixer.weights.surface = 0.4
        mixer.weights.lights = 0.6
        mixer.weights.sky = 0.8
        return mixer
    }()

    /// Settings that must be alike at both ends for the ones beside them to blend.
    static let sameAtBothEnds: Set<String> = [
        "fractal.shape.kind", "fractal.cutout.kind", "fractal.slice4D.isEnabled", "fractal.schedule.isEnabled",
        "fractal.warp.inversionEnabled", "fractal.warp.repeatMode",
        "material.cutFace.isEnabled",
        "ground.isShown", "lighting.fog.isShown", "lighting.separateBackground",
        "lighting.lights.0.kind", "lighting.lights.1.kind", "lighting.lights.2.kind",
        "lighting.skyIsOn", "lighting.emissiveIsOn",
        "lighting.sunIsOn", "lighting.lights.0.isOn", "lighting.lights.1.isOn", "lighting.lights.2.isOn",
        // How a light is held flips at halfway; the light itself crosses in place (step 79).
        "lighting.lights.0.travelsWithCamera", "lighting.lights.1.travelsWithCamera",
        "lighting.lights.2.travelsWithCamera",
    ]

    /// Settings whose blend is the larger of the two ends, which here is `other`'s (the default).
    static let takeTheLarger: Set<String> = ["fractal.foldPasses", "material.gradientCount"]

    /// The scene's parts that stay A's in the mixer; end B carries the rest (`Mixer.Channel`).
    /// A new part must go on one side: here, or into `Mixer.Channel` (its fields, `init(name:from:)`,
    /// `written(into:)`, `blended(into:_:)`, `clamped()` and its `init(from:)`).
    static let partsThatStayWithA: Set<String> = ["camera", "placement", "lens", "post"]

    // MARK: Reading the settings from the saved form

    /// Every setting of a model value by its path in the saved JSON ("lighting.fog.distance").
    /// A list of plain numbers (a colour, a direction) is one setting.
    static func settings(of value: some Encodable) throws -> [String: NSObject] {
        var found: [String: NSObject] = [:]
        func walk(_ json: Any, _ path: String) {
            if let dictionary = json as? [String: Any] {
                for (key, child) in dictionary { walk(child, path.isEmpty ? key : "\(path).\(key)") }
            } else if let list = json as? [Any], !list.allSatisfy({ $0 is NSNumber }) {
                for (index, child) in list.enumerated() { walk(child, "\(path).\(index)") }
            } else if let leaf = json as? NSObject {
                found[path] = leaf
            }
        }
        walk(try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)), "")
        return found
    }

    /// The paths (sorted) where two sets of settings differ; a setting only one has counts.
    static func differences(_ a: [String: NSObject], _ b: [String: NSObject]) -> [String] {
        Set(a.keys).union(b.keys).filter { a[$0] != b[$0] }.sorted()
    }

    static func part(of path: String) -> String { String(path.prefix { $0 != "." }) }

    static var channelParts: Set<String> {
        get throws {
            Set(try settings(of: Mixer.Channel(name: "B", from: changed)).keys.map(part)).subtracting(["name"])
        }
    }

    // MARK: The two scenes are what they claim

    @Test func changedDiffersFromTheDefaultInEverySetting() throws {
        let standard = try Self.settings(of: SceneModel()), changed = try Self.settings(of: Self.changed)
        let unchanged = standard.keys.filter { standard[$0] == changed[$0] }.sorted()
        #expect(unchanged.isEmpty, "Give these a value other than the default in EverySettingTests.changed: \(unchanged)")

        // A setting that is nil by default isn't in the default scene's saved form at all.
        let unset = Self.emptyByDefault(SceneModel()).filter { path in
            !changed.keys.contains { $0 == path || $0.hasPrefix(path + ".") }
        }
        #expect(unset.isEmpty, "Nil by default: give these a value in EverySettingTests.changed: \(unset)")
    }

    /// The paths of a model value's optional fields that are nil, found by reflection (the field
    /// names are the saved form's keys).
    static func emptyByDefault(_ value: Any, _ path: String = "") -> [String] {
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional { return mirror.children.isEmpty ? [path] : [] }
        guard mirror.displayStyle == .struct else { return [] }
        return mirror.children.flatMap { child in
            emptyByDefault(child.value, [path, child.label ?? "?"].filter { !$0.isEmpty }.joined(separator: "."))
        }
    }

    @Test func theBlendEndsDifferInEverySetting() throws {
        let a = try Self.settings(of: Self.other), b = try Self.settings(of: Self.blendEnd)
        let alike = Set(a.keys).union(b.keys).filter { a[$0] == b[$0] }
        #expect(alike == Self.sameAtBothEnds,
                "Give these different values in EverySettingTests.other and .changed: \(alike.symmetricDifference(Self.sameAtBothEnds).sorted())")
    }

    // MARK: The Color and Surface tabs' Resets

    /// Palette, Color Mapping and Upward Tint on Color, and Finish, Texture, Light Through,
    /// Material Mask, Emission and Cut Face on Surface, each put back their own part of the
    /// material: every setting is in exactly one section, so a new one can't be missed or
    /// reset twice. `withDefaultColours()` stays the union of the three Color tab resets.
    @Test func theColorAndFinishResetsSplitEveryMaterialSetting() throws {
        let material = Self.changed.material
        let all = try Self.settings(of: material)
        let paletteReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultPalette())))
        let mappingReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultColorMapping())))
        let tintReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultUpwardTint())))
        let finishReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultFinish())))
        let textureReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultTexture())))
        let lightThroughReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultLightThrough())))
        let maskReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultMaterialMask())))
        let emissionReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultEmission())))
        let cutFaceReset = Set(Self.differences(all, try Self.settings(of: material.withDefaultCutFace())))
        Self.expectEachResetByExactlyOne(
            all: Set(all.keys),
            reset: [paletteReset, mappingReset, tintReset, finishReset, textureReset, lightThroughReset,
                    maskReset, emissionReset, cutFaceReset],
            where: "Material's section resets (withDefaultPalette … withDefaultCutFace)"
        )
        #expect(material.withDefaultPalette().withDefaultColorMapping().withDefaultUpwardTint() == material.withDefaultColours())
        #expect(material.withDefaultColours().withDefaultFinish().withDefaultTexture().withDefaultLightThrough()
            .withDefaultMaterialMask().withDefaultEmission().withDefaultCutFace() == Material())
        #expect(paletteReset.contains("gradientCount") && mappingReset.contains("gradientRepeat")
                && tintReset.contains("slopeAmount") && finishReset.contains("roughness")
                && cutFaceReset.contains("cutFace.colour"))
        // A Reset keeps to its own section: Finish leaves the texture and the glow alone.
        #expect(finishReset.contains("sheen") && textureReset.contains("bumpPattern")
                && lightThroughReset.contains("ior") && maskReset.contains("coatDriver.source")
                && maskReset.contains("mask.position")
                && emissionReset.contains("emissionDriverColour"))
    }

    /// The Fractal, Base Shape, Folds and Fold Transforms sections (step 34d; the
    /// last two as step 69b-1 merged them) each put back their own part of the fractal: every setting is reset by exactly one. Before
    /// this, Fractal's Reset put back the whole fractal and Base Shape's a box of the wrong size.
    ///
    /// One exception since step 68b: the centre goes back to the form of the symmetry the planes
    /// have, and under planes edited by hand, as here, no Reset moves it
    /// (`Fractal.defaultCentre`; `SymmetryTests.resetPutsTheCentreOnTheActiveSymmetrysVertex`
    /// has the named symmetries). All the Resets together still give the default fractal, with
    /// Fractal's after Folds'.
    @Test func theShapeResetsSplitEveryFractalSetting() throws {
        let fractal = Self.changed.fractal
        #expect(Symmetry.matching(fractal) == nil)
        let all = try Self.settings(of: fractal)
        let reset = try Fractal.Section.allCases.map {
            Set(Self.differences(all, try Self.settings(of: fractal.withDefaults($0))))
        }
        Self.expectEachResetByExactlyOne(all: Set(all.keys).subtracting(["centre"]), reset: reset, where: "Fractal.take(_:from:)")
        #expect(!reset.contains { $0.contains("centre") })
        #expect(Fractal.Section.allCases.first == .fractal)
        #expect(Fractal.Section.allCases.reversed().reduce(fractal) { $0.withDefaults($1) } == Fractal())
        #expect(reset[0] == ["iterations", "scale", "foldSmoothness"])
    }

    /// The Lights, Sky Light, Backdrop, Global and Fog sections (steps 34d, 71-1) each put back
    /// their own part of the lighting; whether the fog shows and whether the backdrop is a
    /// separate one are kept by all of them, as the other parts' switches are.
    @Test func theLightResetsSplitEveryLightingSetting() throws {
        let lighting = Self.changed.lighting
        let all = try Self.settings(of: lighting)
        let reset = try Lighting.Section.allCases.map {
            Set(Self.differences(all, try Self.settings(of: lighting.withDefaults($0))))
        }
        let kept: Set = ["fog.isShown", "separateBackground"]
        #expect(lighting.separateBackground != Lighting().separateBackground, "the scene changes the switch")
        Self.expectEachResetByExactlyOne(all: Set(all.keys).subtracting(kept), reset: reset,
                                         where: "Lighting.take(_:from:)")
        #expect(reset.allSatisfy { $0.isDisjoint(with: kept) })
        var expected = Lighting()
        expected.fog.isShown = lighting.fog.isShown
        expected.separateBackground = lighting.separateBackground
        #expect(Lighting.Section.allCases.reduce(lighting) { $0.withDefaults($1) } == expected)
    }

    private static func expectEachResetByExactlyOne(all: Set<String>, reset: [Set<String>], where place: String) {
        for (i, a) in reset.enumerated() {
            for b in reset[(i + 1)...] {
                #expect(a.intersection(b).isEmpty, "Reset by two sections: \(a.intersection(b).sorted())")
            }
        }
        let none = all.subtracting(reset.reduce(Set()) { $0.union($1) })
        #expect(none.isEmpty, "Reset by no section (list it in \(place)): \(none.sorted())")
    }

    // MARK: Loading and clamping

    @Test func saveAndLoadKeepEverySetting() throws {
        let loaded = try SceneFile.scene(from: SceneFile.data(for: Self.changed))
        let lost = Self.differences(try Self.settings(of: loaded), try Self.settings(of: Self.changed))
        #expect(lost.isEmpty, "Lost or changed by a save and load (init(from:) or clamped()): \(lost)")
    }

    /// End B and a timeline key have loading code of their own.
    @Test func aFileKeepsEverySettingInTheMixerAndInAKey() throws {
        let mixer = Self.changedMixer
        var timeline = Timeline()
        timeline.addKey(Self.changed, at: 2)
        let file = try SceneFile.contents(from: SceneFile.data(for: Self.other, mixer: mixer, timeline: timeline))

        let lostInB = Self.differences(try Self.settings(of: file.mixer), try Self.settings(of: mixer))
        #expect(lostInB.isEmpty, "Lost from the mixer by a save and load (Mixer.Channel.init(from:), Mixer.Weights): \(lostInB)")
        let lostInKey = Self.differences(try Self.settings(of: file.timeline.sceneAtKey(0)),
                                         try Self.settings(of: Self.changed))
        #expect(lostInKey.isEmpty, "Lost from a key by a save and load: \(lostInKey)")
    }

    @Test func clampingKeepsEverySetting() throws {
        let changed = try Self.settings(of: Self.changed)
        let scene = Self.differences(try Self.settings(of: Self.changed.clamped()), changed)
        #expect(scene.isEmpty, "Changed by SceneModel.clamped(): \(scene)")

        var timeline = Timeline()
        timeline.addKey(Self.changed, at: 2)
        let key = Self.differences(try Self.settings(of: timeline.clamped().sceneAtKey(0)), changed)
        #expect(key.isEmpty, "Changed in a key by Timeline.clamped(): \(key)")

        let mixer = Self.changedMixer
        #expect(mixer.clamped() == mixer, "Mixer.clamped() changed an end B or a weight that was in range")
    }

    // MARK: Blending

    /// The settings that stay `a`'s both a quarter and three quarters of the way to `b`, though the
    /// ends differ there. (A switch changes at the halfway point, so one sample isn't enough.)
    static func stuck(_ a: SceneModel, _ b: SceneModel, blend: (Double) -> SceneModel) throws -> [String] {
        let endA = try settings(of: a), endB = try settings(of: b)
        let early = try settings(of: blend(0.25)), late = try settings(of: blend(0.75))
        return differences(endA, endB).filter { early[$0] == endA[$0] && late[$0] == endA[$0] }
    }

    @Test func aTimelineBlendMovesEverySetting() throws {
        let a = Self.other, b = Self.blendEnd
        let stuck = Set(try Self.stuck(a, b) { SceneModel.blend(a, b, $0) })
        #expect(stuck == Self.takeTheLarger,
                "No blend rule (Blend.swift; docs/features/mixer.md): \(stuck.symmetricDifference(Self.takeTheLarger).sorted())")
        // The other way round they don't stay: `takeTheLarger`'s settings are larger at `a`, so
        // from `b` they take `a`'s at once. Without this a rule that always kept the first
        // end's value would pass as "the larger" above. (Only these two are asked: 19 other
        // settings stay `b`'s this way round, by rules this check doesn't look into.)
        let stuckFromB = Self.takeTheLarger.intersection(try Self.stuck(b, a) { SceneModel.blend(b, a, $0) })
        #expect(stuckFromB.isEmpty, "These keep the first end's value whichever is larger: \(stuckFromB.sorted())")
        let wrongAtB = Self.differences(try Self.settings(of: SceneModel.blend(a, b, 1)), try Self.settings(of: b))
        #expect(wrongAtB.isEmpty, "At the end of the blend these aren't the end's: \(wrongAtB.sorted())")
    }

    @Test func theMixerMovesWhatBCarriesAndNothingElse() throws {
        let a = Self.other, b = Self.blendEnd
        func mixed(_ amount: Double) -> SceneModel {
            Mixer(b: .init(name: "B", from: b), amount: amount).applied(to: a)
        }
        let carried = try Self.channelParts
        let stuck = Set(try Self.stuck(a, b, blend: mixed).filter { carried.contains(Self.part(of: $0)) })
        #expect(stuck == Self.takeTheLarger,
                "B carries these but the mixer doesn't blend them (Mixer.Channel.blended): \(stuck.symmetricDifference(Self.takeTheLarger).sorted())")

        let endA = try Self.settings(of: a), endB = try Self.settings(of: b)
        for amount in [0.25, 0.75, 1] {
            let moved = Self.differences(try Self.settings(of: mixed(amount)), endA)
            let strays = moved.filter { !carried.contains(Self.part(of: $0)) }
            #expect(strays.isEmpty, "The mixer changed a part B doesn't carry, at \(amount): \(strays)")
        }
        let wrongAtB = Self.differences(try Self.settings(of: mixed(1)), endB)
            .filter { carried.contains(Self.part(of: $0)) }
        #expect(wrongAtB.isEmpty, "With Mix at B these aren't B's (Mixer.Channel.written): \(wrongAtB)")
    }

    /// Swap A and B is meant to keep the picture at any amount, not only at 50 %: B towards A at
    /// 1 − t is the same blend as A towards B at t. (Exactly 50 % is the one exception, and not
    /// tried here: a switch with no in-between goes to end B on a tie, and Swap changes which
    /// end that is.) Numbers may differ in their last bits.
    @Test(arguments: [0.25, 0.4, 0.75])
    func swappingTheEndsKeepsTheMixedScene(amount: Double) throws {
        let a = Self.other, b = Self.blendEnd
        let before = Mixer(b: .init(name: "B", from: b), amount: amount).applied(to: a)
        let swapped = Mixer.Channel(name: "B", from: b).written(into: a)
        let after = Mixer(b: .init(name: "Previous A", from: a), amount: 1 - amount).applied(to: swapped)
        let changed = try Self.unalike(before, after)
        #expect(changed.isEmpty, "Swap at \(amount) changes the mixed scene in: \(changed)")
    }

    /// The same with uneven weights (step 39), through `Mixer.swapped`: a track at weight 0 stays
    /// A's, and every other track's share turns into 1 − its share.
    @Test(arguments: [0.25, 0.4, 0.75, 1])
    func swappingWithWeightsKeepsTheMixedScene(amount: Double) throws {
        let a = Self.other
        var mixer = Mixer(b: .init(name: "B", from: Self.blendEnd), amount: amount)
        mixer.weights.shape = 0
        mixer.weights.surface = 0.3
        mixer.weights.lights = 0.8
        let before = mixer.applied(to: a)
        let (edited, swapped) = try #require(mixer.swapped(with: a))
        let changed = try Self.unalike(before, swapped.applied(to: edited))
        #expect(changed.isEmpty, "Swap at \(amount) with weights changes the mixed scene in: \(changed)")
        #expect(edited.fractal == a.fractal && swapped.weights.shape == 0)
    }

    /// The settings that differ between two scenes beyond the last bits of a number.
    static func unalike(_ one: SceneModel, _ other: SceneModel) throws -> [String] {
        func alike(_ x: NSObject?, _ y: NSObject?) -> Bool {
            if let x = x as? [NSNumber], let y = y as? [NSNumber] {
                return x.count == y.count && zip(x, y).allSatisfy { alike($0, $1) }
            }
            if let x = x as? NSNumber, let y = y as? NSNumber {
                return abs(x.doubleValue - y.doubleValue) <= 1e-9 * max(1, abs(x.doubleValue))
            }
            return x == y
        }
        let one = try settings(of: one), other = try settings(of: other)
        return Set(one.keys).union(other.keys).filter { !alike(one[$0], other[$0]) }.sorted()
    }

    @Test func everyPartIsSortedForTheMixer() throws {
        let parts = Set(try Self.settings(of: Self.changed).keys.map(Self.part))
        let carried = try Self.channelParts
        let unsorted = parts.subtracting(carried).subtracting(Self.partsThatStayWithA)
        #expect(unsorted.isEmpty,
                "Decide whether end B carries these parts: add them to Mixer.Channel or to partsThatStayWithA: \(unsorted.sorted())")
        #expect(carried.isDisjoint(with: Self.partsThatStayWithA) && carried.isSubset(of: parts))
    }

    // MARK: Undo and Swap, through the app's state

    /// Undo covers everything but the camera.
    @Test @MainActor func undoAndRedoCoverEverySettingButTheCamera() throws {
        let (state, undoManager) = AppState.forTestsWithUndo()
        undoManager.asOneEvent { state.load(Self.changed, from: nil, actionName: "Choose Preset") }
        #expect(state.scene == Self.changed)

        undoManager.undo()
        var undone = SceneModel()
        undone.camera = Self.changed.camera
        let notUndone = Self.differences(try Self.settings(of: state.scene), try Self.settings(of: undone))
        #expect(notUndone.isEmpty, "Not undone (or the camera was): \(notUndone)")

        undoManager.redo()
        let notRedone = Self.differences(try Self.settings(of: state.scene), try Self.settings(of: Self.changed))
        #expect(notRedone.isEmpty, "Not redone: \(notRedone)")
    }

    /// Swap exchanges exactly what B carries; undo puts both ends back.
    @Test @MainActor func swapExchangesEverySettingBCarries() throws {
        let (state, undoManager) = AppState.forTestsWithUndo()
        undoManager.asOneEvent { state.load(Self.other, from: nil, actionName: "Choose Preset") }
        undoManager.asOneEvent { state.fillMixerB(named: "B", from: Self.changed, actionName: "Fill B") }
        var mixer = state.mixer
        mixer.amount = 0.25
        undoManager.asOneEvent { state.setMixer(mixer, actionName: "Change Mix") }
        undoManager.asOneEvent { state.swapMixerEnds() }

        let carried = try Self.channelParts
        let a = try Self.settings(of: Self.other), b = try Self.settings(of: Self.changed)
        let scene = try Self.settings(of: state.scene)
        let wrongInScene = scene.keys.filter { scene[$0] != (carried.contains(Self.part(of: $0)) ? b : a)[$0] }.sorted()
        #expect(wrongInScene.isEmpty, "After Swap the scene should have B's (carried parts) or keep A's: \(wrongInScene)")

        let endB = try Self.settings(of: try #require(state.mixer.b))
        let wrongInB = endB.keys.filter { $0 != "name" && endB[$0] != a[$0] }.sorted()
        #expect(wrongInB.isEmpty, "After Swap end B should hold what the scene had: \(wrongInB)")
        #expect(state.mixer.amount == 0.75)

        undoManager.undo()
        #expect(state.scene == Self.other && state.mixer == mixer)
    }
}
