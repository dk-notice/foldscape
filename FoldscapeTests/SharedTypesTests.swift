import Foundation
import simd
@testable import Foldscape
import Testing

/// Metal lays out FrameUniforms as: resolution (uint2, 8 bytes) at offset 0, sampleIndex and
/// randomOffset (uint) at 8 and 12, jitter (float2, 8-byte aligned) at 16, debugView (a 4-byte
/// enum) at 24, writesGuides at 28, tileOrigin (uint2) at 32, detailHeight at 40,
/// beamBlockSize at 44, adaptiveBlockSize at 48, 56 bytes in all (uint2 alignment);
/// PresentUniforms as nine 4-byte values, then three float3 (16-byte aligned) from 48, and
/// headroom, output and grain size at 96–104, 112 in all. If Swift ever disagrees, the GPU reads
/// garbage.
@Suite(.tags(.model))
nonisolated struct SharedTypesTests {
    @Test func frameUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.resolution) == 0)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.sampleIndex) == 8)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.randomOffset) == 12)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.jitter) == 16)
        #expect(MemoryLayout<DebugView>.size == 4)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.debugView) == 24)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.writesGuides) == 28)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.tileOrigin) == 32)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.detailHeight) == 40)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.beamBlockSize) == 44)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.adaptiveBlockSize) == 48)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.writesDriver) == 52)
        #expect(MemoryLayout<FrameUniforms>.stride == 56)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.offset(of: \.sampleCount) == 8)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.offset(of: \.blockSize) == 12)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.offset(of: \.tileSide) == 16)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.offset(of: \.tilesWide) == 20)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.offset(of: \.totalTiles) == 24)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.offset(of: \.exposureScale) == 28)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.offset(of: \.noiseThreshold) == 32)
        #expect(MemoryLayout<AdaptiveEvaluateUniforms>.stride == 40)
        #expect(MemoryLayout<AdaptiveNormalizeUniforms>.offset(of: \.fallbackSamples) == 4)
        #expect(MemoryLayout<AdaptiveNormalizeUniforms>.stride == 8)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.debugView) == 4)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.denoisedWeight) == 8)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.denoisedSampleCount) == 12)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.exposureScale) == 16)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.toneCurve) == 20)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.chromaticAberration) == 32)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.lift) == 48)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.gain) == 64)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.inverseGamma) == 80)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.headroom) == 96)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.output) == 100)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.grainSize) == 104)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.bloom) == 108)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.bloomThreshold) == 112)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.bloomRadius) == 116)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.depthAberration) == 120)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.focusRatio) == 124)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.lensDistortion) == 128)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.hasCurve) == 132)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.curveAll) == 136)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.curveRed) == 156)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.curveGreen) == 176)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.curveBlue) == 196)
        // The band highlight's six 4-byte values (step 70b-2) follow the tone curve's 20 floats.
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.bandHighlight) == 216)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.gradientClamp) == 220)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.gradientMin) == 224)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.gradientMax) == 228)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.gradientRepeat) == 232)
        #expect(MemoryLayout<PresentUniforms>.offset(of: \.gradientOffset) == 236)
        #expect(MemoryLayout<PresentUniforms>.stride == 240)
        #expect(MemoryLayout<BloomUniforms>.stride == 28)
    }
}

/// Metal's float3 is 16 bytes (padded to 4 floats) and 16-byte aligned, and simd_float3
/// matches it. So each vector takes 16 bytes, the eight 4-byte fields land at 64–92, and the
/// struct stays at its 16-byte alignment, 96.
@Suite(.tags(.model))
nonisolated struct CameraUniformsLayoutTests {
    @Test func cameraUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.position) == 0)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.forward) == 16)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.right) == 32)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.up) == 48)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.tanHalfFieldOfView) == 64)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.targetDistance) == 68)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.aspect) == 72)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.near) == 76)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.lensRadius) == 80)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.focusDistance) == 84)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.bokehBlades) == 88)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.bokehRotation) == 92)
        #expect(MemoryLayout<CameraUniforms>.stride == 96)
    }
}

/// Four float3 (16 bytes each), then the cone's cosine, the bounce count and the light count, then
/// three extra lights from 80 (two float3, two floats and the kind: 48 each), then the ground from 224
/// (a float3, a float2, two floats, the mode, three more floats, the ripples' two and their pattern, rounded up to 64).
/// The material: top colour and slope settings (0–28), 5-stop gradient from 32 to 112, finish,
/// emission and gradient driver settings (112–191), cut-face and material drivers (192–351),
/// rounded up to its 16-byte alignment, 352.
@Suite(.tags(.model))
nonisolated struct LightingUniformsLayoutTests {
    @Test func lightingUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.sunLight) == 16)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.skyZenith) == 48)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.sunCosRadius) == 64)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.bounces) == 68)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.lightCount) == 72)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.lights) == 80)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.ground) == 320)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.haloStrength) == 400)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.haloPower) == 404)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.fog) == 408)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.emissiveMultiplier) == 432)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.separateBackground) == 436)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.backgroundHorizon) == 448)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.backgroundZenith) == 464)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.skyBelow) == 480)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.backgroundPool) == 496)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.backgroundRadial) == 512)
        #expect(MemoryLayout<LightingUniforms>.offset(of: \.fogTint) == 528)
        #expect(MemoryLayout<LightingUniforms>.stride == 544)
        #expect(MemoryLayout<FogUniforms>.offset(of: \.start) == 20)
        #expect(MemoryLayout<FogUniforms>.stride == 24)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.centre) == 16)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.height) == 24)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.mode) == 32)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.amount) == 36)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.roughness) == 40)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.metal) == 44)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.ripples) == 48)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.rippleSize) == 52)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.ripplePattern) == 56)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.rippleAngle) == 60)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.ripplePhase) == 64)
        #expect(MemoryLayout<GroundUniforms>.offset(of: \.edgeFade) == 68)
        #expect(MemoryLayout<GroundUniforms>.stride == 80)
        #expect(MemoryLayout<ExtraLightUniforms>.offset(of: \.light) == 16)
        #expect(MemoryLayout<ExtraLightUniforms>.offset(of: \.axis) == 32)
        #expect(MemoryLayout<ExtraLightUniforms>.offset(of: \.cosRadius) == 48)
        #expect(MemoryLayout<ExtraLightUniforms>.offset(of: \.kind) == 56)
        #expect(MemoryLayout<ExtraLightUniforms>.offset(of: \.beamCosOuter) == 60)
        #expect(MemoryLayout<ExtraLightUniforms>.offset(of: \.falloff) == 68)
        #expect(MemoryLayout<ExtraLightUniforms>.offset(of: \.bulbRadius) == 72)
        #expect(MemoryLayout<ExtraLightUniforms>.stride == 80)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.top) == 0)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.slopeAmount) == 24)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradient) == 32)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientCount) == 160)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.roughness) == 172)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.metal) == 176)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.glitterSpread) == 180)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.coat) == 184)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.coatRoughness) == 188)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.hasEmission) == 192)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientEmission) == 196)
        #expect(MemoryLayout<GradientDriver>.size == 4)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientSourceA) == 228)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientSourceB) == 232)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientSourceMix) == 236)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientClamp) == 240)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientMin) == 244)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientMax) == 248)
        #expect(MemoryLayout<MaterialDriverUniforms>.stride == 24)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceColour) == 256)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.emissionDriverColour) == 272)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceEnabled) == 288)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceAmount) == 292)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceColourAmount) == 296)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceRoughness) == 300)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceMetal) == 304)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceCoat) == 308)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.cutFaceEmission) == 312)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.hasMaterialDrivers) == 316)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.roughnessDriver) == 320)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.metalDriver) == 344)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.coatDriver) == 368)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.emissionDriver) == 392)
        #expect(MemoryLayout<BumpPattern>.size == 4)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.sheenColour) == 416)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.translucencyColour) == 432)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.bump) == 448)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.bumpSize) == 452)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.bumpPattern) == 456)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.sheen) == 460)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.sheenRoughness) == 464)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.translucency) == 468)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.translucencyDepth) == 472)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.transmission) == 476)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.subsurfaceColour) == 480)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.ior) == 496)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.absorptionDepth) == 500)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.subsurface) == 504)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.subsurfaceDepth) == 508)
        #expect(MemoryLayout<GradientCurve>.size == 4)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientPosition) == 512)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientMidpoint) == 544)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientCurve) == 576)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.gradientIsUniform) == 580)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.maskEnabled) == 584)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.maskTint) == 592)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.maskLow) == 608)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.maskSetsBump) == 640)
        #expect(MemoryLayout<MaterialUniforms>.offset(of: \.subsurfaceAnisotropy) == 644)
        #expect(MemoryLayout<MaterialUniforms>.stride == 656)
    }

    /// The model's gradient curves reach the GPU as the matching enum values, in order.
    @Test func gradientCurvesMatchSharedTypes() {
        let curves = Material.GradientCurve.allCases.map { GradientCurve($0).rawValue }
        #expect(curves == Array(0..<UInt32(Material.GradientCurve.allCases.count)))
    }

    /// The model's bump patterns reach the GPU as the matching enum values, in order.
    @Test func bumpPatternsMatchSharedTypes() {
        let patterns = Material.BumpPattern.allCases.map { BumpPattern($0).rawValue }
        #expect(patterns == Array(0..<UInt32(Material.BumpPattern.allCases.count)))
    }

    /// The model's gradient sources reach the GPU as the matching enum values, in order.
    @Test func gradientDriversMatchSharedTypes() {
        let drivers = Material.GradientSource.allCases.map { GradientDriver($0).rawValue }
        #expect(drivers == Array(0..<UInt32(Material.GradientSource.allCases.count)))
    }

    /// One model gradient colour per GPU slot.
    @Test func gradientColourCountMatchesSharedTypes() {
        #expect(Material.gradientColourCount == Int(MaxGradientColours))
        #expect(Material.defaultGradientColours.count == Material.gradientColourCount)
        #expect(Material.gradientCountRange.upperBound == Material.gradientColourCount)
    }

    /// The model's bounce limit and the shader's fixed loop must agree.
    @Test func bounceLimitMatchesSharedTypes() {
        #expect(Lighting.bounceRange.upperBound == Int(MaxBounces))
    }

    /// The model's extra-light limit and the shader's fixed array must agree.
    @Test func extraLightLimitMatchesSharedTypes() {
        #expect(Lighting.maxExtraLights == Int(MaxExtraLights))
    }
}

/// float3x3 is three 16-byte columns (48 bytes), then the float3 shift: 64 per transform.
/// FractalUniforms: 7 plane normals (112 bytes), 20 pre-rotations (960) from 112, the pre-shift at
/// 1072, the post-transform at 1088, the shift between folds and the centre at 1152 and 1168, then
/// scale, fold passes and folds-twice at 1184–1192, the 16-byte base shape at 1196, the morph's
/// second shape at 1212 and its amount at 1228, then the placement (step 23c) at its 16-byte
/// alignment, 1232: its matrix (48), position (16) and size, 80 bytes with padding. Then the box and
/// sphere folds (step 47a), fold smoothness (step 53), and cutout kind (step 54) at 1312–1336,
/// followed by cutoutPlane (1344), cutoutSphere (1360), 4D slice (step 55, 1376–1471), Menger/mid-fold
/// and hybrid schedule (1472–1695), and space warp fields (1696+).
@Suite(.tags(.model))
nonisolated struct FractalUniformsLayoutTests {
    @Test func fractalUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<FractalTransformUniforms>.offset(of: \.translation) == 48)
        #expect(MemoryLayout<FractalTransformUniforms>.stride == 64)
        #expect(MemoryLayout<BaseShapeKind>.size == 4)
        #expect(MemoryLayout<CutoutKind>.size == 4)
        #expect(MemoryLayout<SpaceWarpRepeatMode>.size == 4)
        #expect(MemoryLayout<BaseShapeUniforms>.offset(of: \.rounding) == 12)
        #expect(MemoryLayout<BaseShapeUniforms>.stride == 16)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.planes) == 0)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.preRotations) == 112)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.preShift) == 1072)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.postTransform) == 1088)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.shiftBetweenFolds) == 1152)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.centre) == 1168)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scale) == 1184)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.foldPasses) == 1188)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.foldsTwice) == 1192)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.shape) == 1196)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.morphShape) == 1212)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.morphAmount) == 1228)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.placement) == 1232)
        #expect(MemoryLayout<PlacementUniforms>.offset(of: \.position) == 48)
        #expect(MemoryLayout<PlacementUniforms>.offset(of: \.size) == 64)
        #expect(MemoryLayout<PlacementUniforms>.stride == 80)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.boxFold) == 1312)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.boxFoldLimit) == 1316)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.sphereFold) == 1320)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.sphereInnerRadius) == 1324)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.sphereOuterRadius) == 1328)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.foldSmoothness) == 1332)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.cutoutKind) == 1336)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.cutoutPlane) == 1344)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.cutoutSphere) == 1360)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.sliceRotation4D) == 1376)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.foldAxis4D) == 1440)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.sliceParams4D) == 1456)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.mengerFold) == 1472)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.mengerOffset) == 1476)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.midFoldSplit) == 1480)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.hasMidFoldRotation) == 1484)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.midFoldRotation) == 1488)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleEnabled) == 1536)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleStart) == 1540)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.schedulePlaneCount) == 1544)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleFoldPasses) == 1548)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleScale) == 1552)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleMengerFold) == 1556)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleBoxFold) == 1560)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleSphereFold) == 1564)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scheduleCentre) == 1568)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.schedulePlanes) == 1584)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.warpInversionEnabled) == 1696)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.warpAxis) == 1700)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.warpRepeatMode) == 1704)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.warpRepeatAxes) == 1708)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.warpInversionSphere) == 1712)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.warpParams) == 1728)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.warpRepeatSpacing) == 1744)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.unwarpedBoundingRadius) == 1760)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.boundingRadius) == 1764)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.isUnbounded) == 1768)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.iterations) == 1772)
        #expect(MemoryLayout<FractalUniforms>.stride == 1776)
    }

    /// The model's plane limit and the GPU struct's slots must agree.
    @Test func planeLimitMatchesSharedTypes() {
        #expect(Fractal.planeCountRange.upperBound == Int(MaxFoldPlanes))
        #expect(Fractal.foldPassRange.upperBound == Int(MaxFoldPasses))
        #expect(Fractal.iterationRange.upperBound == Int(MaxIterations))
    }

    /// The model's shape kinds reach the GPU as the matching enum values, in order. The sphere
    /// is the one kind without a value of its own: it is sent as a box rounded by its whole
    /// half-side, which is a sphere (step 69d; `ExtendedStackTests.aSphereIsMeasuredAsATrueBall`).
    @Test func shapeKindsMatchSharedTypes() {
        let ownKinds = BaseShape.Kind.allCases.filter { $0 != .sphere }
        let kinds = ownKinds.map { BaseShapeUniforms(BaseShape(kind: $0)).kind.rawValue }
        #expect(kinds == Array(0..<UInt32(ownKinds.count)))
        let sphere = BaseShapeUniforms(BaseShape(kind: .sphere, size: 0.7, rounding: 0.1))
        #expect(sphere.kind == .box && sphere.rounding == sphere.size)
    }

    /// The model's cutout kinds reach the GPU as the matching enum values, in order.
    @Test func cutoutKindsMatchSharedTypes() {
        let kinds = Cutout.Kind.allCases.map { CutoutKind($0).rawValue }
        #expect(kinds == Array(0..<UInt32(Cutout.Kind.allCases.count)))
    }

    /// The model's space-warp repeat modes reach the GPU as the matching enum values, in order.
    @Test func spaceWarpRepeatModesMatchSharedTypes() {
        let modes = SpaceWarp.RepeatMode.allCases.map { SpaceWarpRepeatMode($0).rawValue }
        #expect(modes == Array(0..<UInt32(SpaceWarp.RepeatMode.allCases.count)))
    }

    /// Without a rotation step every iteration gets the pre-transform's own matrix; with one,
    /// iteration i turns by i steps more.
    @Test func rotationStepGrowsEachIteration() {
        var fractal = Fractal()
        fractal.preTransform.rotation = [10, 0, 0]
        let plain = FractalUniforms(fractal)
        let single = FractalTransformUniforms(fractal.preTransform).rotation
        #expect(plain.preRotations.0 == single && plain.preRotations.19 == single)
        fractal.rotationStep = [5, 0, 0]
        let stepped = FractalUniforms(fractal)
        let third = simd_float3x3(Rotation.matrix(degrees: [20, 0, 0]))
        #expect(stepped.preRotations.0 == single)
        #expect(stepped.preRotations.2 == third)
    }

    /// The reference shape's post-rotation (z then x) matches step 2's two twists, and its
    /// planes are the six reference folds sent as exact floats.
    @Test func referenceUniformsMatchStepTwo() {
        let uniforms = FractalUniforms(.reference)
        let diagonal = (0.5 as Double).squareRoot()
        let (cz, sz) = (cos(0.20), sin(0.20)), (cx, sx) = (cos(0.12), sin(0.12))
        let expected = simd_double3x3(rows: [[cz, -sz, 0], [cx * sz, cx * cz, -sx], [sx * sz, sx * cz, cx]])
        let actual = uniforms.postTransform.rotation
        for column in 0..<3 {
            for row in 0..<3 {
                #expect(abs(Double(actual[column][row]) - expected[column][row]) < 1e-6)
            }
        }
        #expect(uniforms.planes.0 == simd_float4(1, 0, 0, 0))
        #expect(uniforms.planes.3 == simd_float4(Float(diagonal), -Float(diagonal), 0, 0))
        #expect(uniforms.planes.6 == simd_float4(0, 0, 0, 0))

        var offsetFractal = Fractal.reference
        offsetFractal.planes[0].offset = 0.25
        let offsetUniforms = FractalUniforms(offsetFractal)
        #expect(offsetUniforms.planes.0 == simd_float4(1, 0, 0, 0.25))
    }
}
