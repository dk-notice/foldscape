import Foundation

/// The bars of the inspector's rows that the range sheets render (`RangeSheets`, step 28b): each
/// is defined once here, and both the row and the sheet read it, so the bar judged on a sheet is
/// the bar in the window. In the units the row shows (percent for the rows that show percent).
/// To judge a new range or curve: change it here, run the sheet, look.
/// Why each has its range: `docs/features/inspector.md`, Decisions.
nonisolated extension SliderTravel {
    // Light tab. Curved, so 0 is still off and the low values have room.
    static let lightBrightness = SliderTravel(range: 0...8, scale: .curved)
    /// Half as long: at 4 a headlight has turned the default shape white, a sun or a fill
    /// light only at 8.
    static let headlightBrightness = SliderTravel(range: 0...4, scale: .curved)
    /// Up to all round (360), so the bar's right end is the bare bulb a new headlight starts
    /// as. Logarithmic, so the spots have room: from 100° up most lenses see no edge at all.
    static let beamWidth = SliderTravel(range: 10...Light.allRoundBeam, scale: .logarithmic)
    static let beamEdge = SliderTravel(range: Light.beamEdgeRange)
    static let headlightFalloff = SliderTravel(range: Light.falloffRange)
    /// Curved: the light is usually carried a little way, and inside a hollow a small share of
    /// the orbit distance is already at the far wall.
    static let headlightDistance = SliderTravel(range: 0...1, scale: .curved)
    /// Curved: 0 is a crisp point light, small bulbs (0.05…0.5) get half the bar, up to 2 for wide wrap.
    static let localLightRadius = SliderTravel(range: 0...2, scale: .curved)
    /// A local light's "Full at", the distance where its Brightness arrives.
    static let localLightReference = SliderTravel(range: 0...15, scale: .curved)
    /// A local light's Distance: how far the bulb is from the spot it aims at (step 82-2; the
    /// Distance to Aim tile of step 82 until then), in world
    /// units or camera distances. What is near depends on the zoom (a bulb off a surface in a
    /// deep zoom stands millionths of a unit out, one lighting a whole shape tens), so the
    /// tile shows no bar and scrubs by a share of its value, as Fog's Distance does; this is
    /// only the span a scrub or an arrow key stays inside. A bar with ends would pin a value
    /// beyond them to the end at the first point of a scrub.
    static let localLightDistance = SliderTravel(range: 1e-9...Light.localDistanceRange.upperBound, scale: .logarithmic)
    /// Radius and Full at of a bulb that travels with the camera, in camera distances (step
    /// 78-1). 1 is the camera's own distance from its target: curved, so the bar's first half
    /// is near the lens.
    static let travellingLightRadius = SliderTravel(range: 0...1, scale: .curved)
    static let travellingLightReference = SliderTravel(range: 0...4, scale: .curved)
    /// Straight, where a far light's is curved: a bulb carried ahead softens its shadows
    /// visibly all the way up to its limit of 45°.
    static let headlightSize = SliderTravel(range: Light.headlightSizeRange)
    /// The sun's and a directional light's Size, to a quarter of the sky (chosen on step
    /// 71-3's sheets). A cube, not the usual square: the bar's first half is 0–11° and 15°
    /// sits at 55 %, so the small sizes, where a shadow's edge changes most, keep their room.
    static let lightSize = SliderTravel(range: Lighting.sunSizeRange, scale: .curved, power: 3)
    static let skyBrightness = SliderTravel(range: 0...2, scale: .curved)
    static let skyBelowAmount = SliderTravel(range: Lighting.skyBelowAmountRange)
    /// The backdrop pool's size, in picture heights: logarithmic, a small spot to a wash
    /// wider than the frame.
    static let backdropPoolSize = SliderTravel(range: 0.1...2, scale: .logarithmic)
    /// Curved so 0 mutes all surface emission, 0…2 has room around default 1, and strong boosts stay reachable.
    static let emissiveMultiplier = SliderTravel(range: 0...8, scale: .curved)
    static let halo = SliderTravel(range: 0...5)
    static let haloSize = SliderTravel(range: 2...45)
    /// The range sheets' row only: the tile has no bar since step 71-2 (`Inspector+Fog`).
    static let fogDistance = SliderTravel(range: 1...1000, scale: .logarithmic)
    static let fogHug = SliderTravel(range: 0...4)
    static let fogScatter = SliderTravel(range: Fog.scatterRange)
    static let fogAnisotropy = SliderTravel(range: Fog.anisotropyRange)
    static let fogTintAmount = SliderTravel(range: Fog.tintAmountRange)
    /// As the sky's Brightness: the fog's own color is a light like the sky's.
    static let fogTintBrightness = SliderTravel(range: 0...2, scale: .curved)
    /// In camera distances: 1 is the orbit target, 2 well behind most shapes.
    static let fogStart = SliderTravel(range: 0...2)
    /// The range sheets' row only: the tile has no bar since step 71-2 (`Inspector+Ground`).
    static let groundHeight = SliderTravel(range: -5...5)
    static let groundRoughness = SliderTravel(range: Ground.shineRange)
    static let groundMetal = SliderTravel(range: Ground.shineRange)
    static let groundRadius = SliderTravel(range: 0.5...50, scale: .logarithmic)
    static let groundEdgeFade = SliderTravel(range: Ground.edgeFadeRange)
    /// By 0.25 a reflection is broken up beyond telling (the ripple sheets, step 30c).
    static let groundRipples = SliderTravel(range: 0...0.3)
    static let groundRippleSize = SliderTravel(range: 0.02...5, scale: .logarithmic)
    static let groundRippleAngle = SliderTravel(range: Ground.rippleAngleRange)
    /// 0…10 wave cycles on the bar for quick scrubbing; type any value in ±1000 for long clips.
    static let groundRipplePhase = SliderTravel(range: 0...10)

    // Lens and post.
    /// Curved, to 8 % (step 72-3; it was straight, 0…2): on the sheets' 480-pixel tiles little showed
    /// below about 1 % and a close-up wants 3–6 %. A cube, the "stop-like" spacing
    /// first planned, left the first four of seven tiles alike.
    static let aperture = SliderTravel(range: 0...8, scale: .curved)
    static let bokehRotation = SliderTravel(range: Lens.bokehRotationRange)
    static let exposure = SliderTravel(range: -4...4)
    /// Curved: 0 is off, subtle halos (0.05…0.5) get half the bar, up to 2 for strong glow.
    static let bloom = SliderTravel(range: Post.bloomRange, scale: .curved)
    /// Curved: 0…2.5 gets half the bar where most emissive and specular thresholds sit.
    static let bloomThreshold = SliderTravel(range: Post.bloomThresholdRange, scale: .curved)
    static let bloomRadius = SliderTravel(range: Post.bloomRadiusRange)
    static let vignette = SliderTravel(range: 0...2)
    static let grain = SliderTravel(range: 0...5)
    /// Curved, to 2.5 % (step 72-3; it was straight, 0…0.5): the subtle 0.1–0.2 % sits a
    /// quarter of the way along, and the strong fringes typed before are on the bar.
    static let chromaticAberration = SliderTravel(range: 0...2.5, scale: .curved)
    static let depthAberration = SliderTravel(range: 0...0.5)
    static let lensDistortion = SliderTravel(range: Post.lensDistortionRange)
    static let gradeLift = SliderTravel(range: -0.2...0.2)
    static let gradeGamma = SliderTravel(range: 0.5...2, scale: .logarithmic)
    static let gradeGain = SliderTravel(range: 0.5...1.5)
    static let curvePoint = SliderTravel(range: ToneCurveSpline.Channel.range)

    // Surface and placement.
    static let slopeAmount = SliderTravel(range: Material.amountRange)
    static let slopeAngle = SliderTravel(range: Material.slopeAngleRange)
    static let gradientRepeat = SliderTravel(range: Material.gradientRepeatRange, scale: .logarithmic)
    static let gradientBound = SliderTravel(range: 0...1.5)
    static let roughness = SliderTravel(range: Material.amountRange)
    static let metal = SliderTravel(range: Material.amountRange)
    static let glitterSmoothing = SliderTravel(range: Material.amountRange, scale: .curved)
    static let coat = SliderTravel(range: Material.amountRange)
    static let coatRoughness = SliderTravel(range: Material.amountRange)
    static let bump = SliderTravel(range: Material.bumpRange)
    static let bumpSize = SliderTravel(range: Material.bumpSizeRange, scale: .logarithmic)
    static let sheen = SliderTravel(range: Material.amountRange)
    static let sheenRoughness = SliderTravel(range: Material.amountRange)
    static let translucency = SliderTravel(range: Material.amountRange, scale: .curved)
    static let translucencyDepth = SliderTravel(range: Material.translucencyDepthRange, scale: .logarithmic)
    static let transmission = SliderTravel(range: Material.amountRange)
    static let ior = SliderTravel(range: Material.iorRange)
    static let absorptionDepth = SliderTravel(range: Material.absorptionDepthRange, scale: .logarithmic)
    static let subsurface = SliderTravel(range: Material.amountRange)
    static let subsurfaceDepth = SliderTravel(range: Material.subsurfaceDepthRange, scale: .logarithmic)
    static let subsurfaceAnisotropy = SliderTravel(range: Material.subsurfaceAnisotropyRange)
    static let cutFaceColourAmount = SliderTravel(range: Material.amountRange)
    /// The Material Mask's band (step 70e-1). Most patterns run 0…1; a number past the bar's
    /// ends can still be typed (a band converted from a driver reaches past them).
    static let maskPosition = SliderTravel(range: 0...1)
    static let maskWidth = SliderTravel(range: 0...1)
    /// Half the Width's bar: a feather longer than half the band never reaches full strength.
    static let maskFeather = SliderTravel(range: 0...0.5)
    static let maskTintAmount = SliderTravel(range: Material.amountRange)
    /// Curved so 0 is off, subtle embers have room, and strong light-casting cores are reachable.
    static let emission = SliderTravel(range: 0...12, scale: .curved)
    /// The Emission driver's Low and High, steeper than `emission`: with a driver over the
    /// whole surface 0.025 already glows and 3 is white, so on `emission`'s square the second
    /// of seven tiles was washed out. A fourth power gives 0–0.1 the first 30% of the bar
    /// (step 70-2b's sheets, against a square and a cube).
    static let emissionDriver = SliderTravel(range: 0...12, scale: .curved, power: 4)
    /// A cut face lights only itself, so it wants less room near zero than a driver: a cube
    /// stepped most evenly (the same sheets; with a fourth power the first two tiles matched).
    static let cutFaceEmission = SliderTravel(range: 0...12, scale: .curved, power: 3)
    static let position = SliderTravel(range: Placement.positionRange)

    // Fractal tab, Box and Sphere Folds (step 47a), judged with both folds on: below a limit of 0.5
    // the default shape is gone, above 1.5 it swells past the camera; the inner radius does
    // nothing at or above the outer one and most below 0.7.
    static let boxFoldLimit = SliderTravel(range: 0.25...2)
    static let sphereOuterRadius = SliderTravel(range: 0...2)
    static let sphereInnerRadius = SliderTravel(range: 0...1)
    // Fractal tab, Fold Planes: per-plane offset (range and curve checked on RangeSheets).
    static let planeOffset = SliderTravel(range: -0.6...0.6)
    // Fractal tab, Fractal: Softness, the smooth mirror creases. Straight to 0.3 (step 69a-2):
    // of four bars tried on sheets it had the most even steps on the default shape and on
    // Brain Coral. Curved to 0.6 before, where the first three of seven tiles looked
    // alike and the last three were featureless blobs.
    static let foldSmoothness = SliderTravel(range: 0...0.3)
    // Transform tab, Cutout: flat slice offset and spherical cavity radius/center (step 54; checked on RangeSheets).
    static let cutoutOffset = SliderTravel(range: -2...2)
    static let cutoutRadius = SliderTravel(range: 0...2.5)
    static let cutoutCenter = SliderTravel(range: -2...2)
    // Transform tab, 4D Slice: 0…360° seamless loop angles, slice W offset, and 4th-axis center (step 55; checked on RangeSheets).
    static let slice4DAngle = SliderTravel(range: 0...360)
    static let slice4DW = SliderTravel(range: -1.5...1.5)
    static let slice4DCentreW = SliderTravel(range: Slice4D.centreWRange)
    // Fractal tab, Menger fold, interleaved mid-fold, and Hybrid Schedule (step 59; checked on RangeSheets).
    static let mengerOffset = SliderTravel(range: Fractal.mengerOffsetRange)
    static let midFoldRotation = SliderTravel(range: -45...45)
    static let scheduleScale = SliderTravel(range: Fractal.scaleRange)
    // Transform tab, Space Warp (step 60; checked on RangeSheets).
    static let inversionRadius = SliderTravel(range: 0.5...3.5)
    static let inversionCenter = SliderTravel(range: -3...3)
    static let warpTwist = SliderTravel(range: -90...90)
    static let warpBend = SliderTravel(range: -45...45)
    static let repeatSpacing = SliderTravel(range: 1...10)
    static let maxMarchDistance = SliderTravel(range: 10...200, scale: .logarithmic)
}
