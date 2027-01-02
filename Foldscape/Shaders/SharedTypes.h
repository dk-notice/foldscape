// Structs shared by the CPU (Swift) and the GPU (Metal).
//
// Every struct passed between them is defined here, once. Swift sees this file through
// the bridging header; Metal shaders #include it directly. Defining a struct twice invites
// the classic bug where both sides disagree about its layout and the GPU reads garbage.

#ifndef SharedTypes_h
#define SharedTypes_h

#include <simd/simd.h>

// What the kernel writes for each pixel: the lit image, or one of the debug views that
// show what the marcher did. A plain value rather than a Metal function constant: it only
// picks the colour written after marching and every pixel takes the same branch, so it
// changes nothing about the loops and switching is instant.
// `enum_extensibility(closed)` makes Swift import it as a real enum (.shaded, .normals, …).
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    DebugViewShaded = 0,  // the path-traced picture
    DebugViewNormals,     // surface direction as colour
    DebugViewSteps,       // how many distance estimates each ray took
    DebugViewDepth,       // how far along the ray the surface is
    DebugViewDistance,    // the distance estimate on a plane through the camera's target
    DebugViewAlbedo,      // the surface colour the denoiser is given (a guide image)
    DebugViewMotion,      // how far each pixel moved since the last frame (a guide image)
    DebugViewMask,        // the Material Mask: base black, accent white (Show Mask, step 70e-1)
    // Not a view (never in the View menu): writes how far along the ray the surface (or the
    // ground) is, or −1 for a miss, −2 if the camera is inside. Renderer+SurfaceProbe renders one
    // pixel of it to find the surface under the pointer; Renderer+CameraProbes small pictures of
    // it for Frame Shape, Get Out and the shape's lowest point. (The name is from step 8.)
    DebugViewFocusProbe,
} DebugView;

// Indices of the Metal function constants: values baked in when a pipeline is compiled,
// for settings that change a loop's structure or register footprint. The renderer caches
// one pipeline per combination. (Iteration count is a plain uniform in FractalUniforms:
// measured within ±2.4 % on Apple Silicon while cutting pipeline combinations 21×, step 62.)
typedef enum : uint32_t {
    FunctionConstantFoldPlaneCount = 0,  // how many of FractalUniforms.planes are used (uint)
    FunctionConstantFoldsRepeat = 1,     // FractalUniforms.foldPasses can be above 1 (bool; unset = no)
    FunctionConstantExtendedStack = 2,   // the megastructure options are in use (bool; unset = no)
    FunctionConstantBoxAndSphereFolds = 3,  // the box or sphere fold is on (bool; unset = no)
    FunctionConstantSmoothFolds = 4,     // smooth mirror creases are on (bool; unset = no)
    FunctionConstantCutout = 5,          // post-iteration slice or sphere cutout is on (bool; unset = no)
    FunctionConstantSlice4D = 6,         // 4D KIFS extension and 3D slice are on (bool; unset = no)
    FunctionConstantMengerFold = 7,      // conditional-Z Menger fold is on (bool; unset = no)
    FunctionConstantSchedule = 8,        // per-iteration hybrid fold & scale schedule is on (bool; unset = no)
    FunctionConstantSpaceWarp = 9,       // pre-iteration space warps or infinite repetition are on (bool; unset = no)
} FunctionConstant;

// The most fold planes a fractal can have (Fractal.planeCountRange must agree).
#define MaxFoldPlanes 7

// The most passes through the fold planes per iteration (Fractal.foldPassRange must agree).
// The count is a plain value; only whether passes repeat at all is a function constant.
#define MaxFoldPasses 5

// The most bounces a light path can have (Lighting.bounceRange must agree). The path loop
// runs to LightingUniforms.bounces, capped at this maximum: a plain value, not a
// function constant, because a constant would multiply the pipelines by 8 for a speed gain
// measured at about 1% (step 5; docs/features/rendering.md).
#define MaxBounces 8

// Per-sample values the renderer hands to renderSample.
typedef struct {
    simd_uint2 resolution;  // size of the accumulation image, in pixels (not points)
    uint32_t sampleIndex;   // 0 for the first sample after a reset
    // Added to the sample index to seed the random numbers. 0 for offscreen renders, so they
    // repeat exactly. The window counts frames here, so successive one-sample frames for the
    // denoiser get fresh noise instead of the same noise every frame.
    uint32_t randomOffset;
    // Where in each pixel the ray goes. Below 0: sample 0 at the centre, later samples at a
    // random point per pixel (anti-aliasing by averaging). Otherwise 0…1 across the pixel,
    // the same for every pixel: the denoiser wants one known shift per frame ("jitter").
    simd_float2 jitter;
    DebugView debugView;
    uint32_t writesGuides;  // 1: write the guide images at texture(1…6) for the denoiser
    // Where this pass's threads start in the image. The window draws the whole image at once
    // (0, 0); the final render draws a tile at a time (FinalRender), with the same random
    // numbers per pixel, so tiling never changes the picture.
    simd_uint2 tileOrigin;
    // Reference vertical pixel count for marcher stopping, normals, bounce lift-off, glitter
    // smoothing, and water-ripple filtering (`pixelAngle`). 0 (every normal render): uses
    // `resolution.y` untouched so viewport, offscreen, and final renders stay bit-identical.
    // Above 0 (thumbnails): uses `max(resolution.y, detailHeight)` so small thumbnails march
    // into fine cavities and creases just like a Retina viewport.
    float detailHeight;
    // Pixel block width of the conservative coarse beam-prepass texture at texture(7).
    // 0: no beam prepass; primary rays march straight from `tEnter`.
    uint32_t beamBlockSize;
    // Pixel block width of adaptive export sampling (texture(8) variance, texture(9) block counts).
    // 0: standard uniform accumulation (viewport, offscreen tests, non-adaptive exports).
    uint32_t adaptiveBlockSize;
    // 1: write the gradient driver image at texture(10) (the ramp editor's histogram, eyedropper
    // and band highlight read it, and the Material Mask's band bar; only the window asks for
    // it, steps 70b-2 and 70e-2).
    uint32_t writesDriver;
} FrameUniforms;

// Settings for `evaluateAdaptiveBlocks` (AdaptiveExport.metal, step 62).
typedef struct {
    simd_uint2 resolution;
    uint32_t sampleCount;    // samples completed by active blocks so far (at least 2)
    uint32_t blockSize;      // adaptive block side in pixels (8)
    uint32_t tileSide;       // FinalRender tile side in pixels (512)
    uint32_t tilesWide;      // tile grid width
    uint32_t totalTiles;     // tilesWide * tilesHigh (index of global active block total)
    float exposureScale;     // 2^exposure so convergence is judged in display-referred brightness
    float noiseThreshold;    // perceptual standard-error ceiling
} AdaptiveEvaluateUniforms;

// Settings for `normalizeAdaptiveAccumulation` (AdaptiveExport.metal, step 62).
typedef struct {
    uint32_t blockSize;
    uint32_t fallbackSamples;  // sample count for blocks that stayed active to the end
} AdaptiveNormalizeUniforms;

// The tone curves of the post stack (Model/Post.ToneMap, Present.metal).
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    ToneCurveACES = 0,
    ToneCurveAgX,
    ToneCurveFilmic,
    ToneCurveUchimura,
} ToneCurve;

// What the present pass writes (FinalImage picks it for each file format).
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    // The finished picture in linear light; an sRGB texture encodes it on write. The window
    // and 8-bit images.
    PresentOutputPicture = 0,
    // The finished picture, sRGB-encoded by the shader, for a texture that doesn't encode
    // (16-bit integer PNGs).
    PresentOutputEncoded,
    // The light before the tone curve: exposure, chromatic aberration and vignette only,
    // with nothing clipped (OpenEXR, for finishing in another app).
    PresentOutputSceneLight,
} PresentOutput;

// What presentImage needs to turn the accumulated sum into the picture on screen.
// Everything after the first four values is the post stack (Model/Post); the debug views skip it.
typedef struct {
    uint32_t sampleCount;   // how many samples the accumulation holds (at least 1)
    DebugView debugView;    // only the shaded view gets post; debug colours are shown as they are
    float denoisedWeight;   // 0…1: how much of the picture is the denoised image (texture 2), the rest raw
    uint32_t denoisedSampleCount;  // the denoised image is scaled like a sum of this many samples
    float exposureScale;    // 2^exposure, applied to linear light before the tone curve
    ToneCurve toneCurve;
    float vignette;         // the corner's light is × 0.45^vignette
    float grain;            // peak-to-peak noise in screen values
    float chromaticAberration;  // red drawn from (1 + this) × the distance from the centre, blue from (1 − this) ×
    // The grade (Model/Grade), per channel, on screen values: (gain · (x + lift · (1 − x)))^inverseGamma.
    simd_float3 lift;
    simd_float3 gain;
    simd_float3 inverseGamma;
    // How many times brighter than white the screen can show right now (1: an ordinary
    // screen, or HDR off). Above 1 the brightest part of the picture is stretched up to it.
    float headroom;
    PresentOutput output;
    // Grain clumps are this many pixels across (at least 1): the picture's height ÷
    // GrainReferenceHeight, so grain looks the same at any size (docs/math.md, "Post").
    float grainSize;
    // Optical bloom, depth-coupled CA, lens distortion, and 5-point tone curve (step 66a).
    float bloom;            // 0 is off; >0 adds multi-level bloom before tone curve
    float bloomThreshold;   // linear threshold above which light blooms
    float bloomRadius;      // 0…1 spread of the bloom pyramid
    float depthAberration;  // depth-coupled chromatic aberration scaled by distance from focus
    float focusRatio;       // Lens.focus (focusDistance / targetDistance), for depth-coupled CA
    float lensDistortion;   // −0.5 pincushion … +0.5 barrel; 0 is off
    uint32_t hasCurve;      // 1 if any tone curve channel differs from identity
    float curveAll[5];      // Y values at X = 0, 0.25, 0.5, 0.75, 1.0
    float curveRed[5];
    float curveGreen[5];
    float curveBlue[5];
    // The band highlight (step 70b-2, Renderer/BandHighlight.swift): 1 dims everything but the
    // part of the fractal one gradient stop colours. The rest is the gradient's mapping, to turn
    // the driver image's values (texture 4) into places along the table of weights (texture 5).
    uint32_t bandHighlight;
    uint32_t gradientClamp;
    float gradientMin;
    float gradientMax;
    float gradientRepeat;
    float gradientOffset;
} PresentUniforms;

// Settings for the multi-level optical bloom pyramid passes in Present.metal (step 66a).
typedef struct {
    uint32_t sampleCount;
    float denoisedWeight;
    uint32_t denoisedSampleCount;
    float exposureScale;
    float threshold;
    float knee;
    float radius;
} BloomUniforms;

// The picture height, in pixels, at which grain is one pixel: about the window's height on
// the owner's screen (930 points, less the title bar, × 2), so the window's grain looks as
// it did in step 9.
#define GrainReferenceHeight 1800.0

// The camera, reduced to what generating a ray needs. The CPU keeps the camera in
// Double (OrbitCamera); this float copy is made fresh each frame by the renderer.
// Through a pinhole, each pixel's ray starts at `position` and points along
//   forward + x · right + y · up,  with x, y scaled by tanHalfFieldOfView (and aspect for x);
// a lens moves the start to a point on the lens and aims it at the same point in focus.
typedef struct {
    simd_float3 position;
    simd_float3 forward;     // unit vectors, mutually perpendicular
    simd_float3 right;
    simd_float3 up;
    float tanHalfFieldOfView;  // tan(vertical field of view / 2)
    float targetDistance;      // from the camera to the point it orbits; scales the debug views
    float aspect;              // image width ÷ height
    float near;                // the near plane of the depth guide image (docs/math.md, "Guide images")
    // The thin lens (Model/Lens, docs/math.md "Depth of field"), in world units. A radius of 0
    // is a pinhole: no lens sample is drawn, so the picture is exactly the pinhole one.
    float lensRadius;
    float focusDistance;       // from the camera to the plane of sharp focus, along `forward`
    uint32_t bokehBlades;      // 0: circular disc, 5…9: polygonal diaphragm (step 66a)
    float bokehRotation;       // radians, rotation of the polygonal diaphragm
} CameraUniforms;

// A rotation then a shift, applied to the point once per iteration (Model/FractalTransform).
// The rotation arrives as a matrix, built once per frame on the CPU from the three angles.
typedef struct {
    simd_float3x3 rotation;
    simd_float3 translation;
} FractalTransformUniforms;

// The most iterations a fractal can have (Fractal.iterationRange must agree): one pre-rotation each.
#define MaxIterations 20

// The base shape's kinds (Model/BaseShape.Kind), in the same order. The model's sphere has no
// value here: it arrives as a box with rounding equal to size, which is a sphere
// (BaseShapeUniforms.init, step 69d).
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    BaseShapeBox = 0,
    BaseShapeBevelledBox,
    BaseShapeCylinder,
    BaseShapeRing,
    BaseShapeSlab,
} BaseShapeKind;

// Post-iteration cutout kinds (Model/Cutout.Kind, step 54), in the same order.
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    CutoutOff = 0,
    CutoutSlice,
    CutoutSphere,
} CutoutKind;

// Pre-iteration infinite spatial repetition modes (Model/SpaceWarp.RepeatMode, step 60), in the same order.
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    SpaceWarpRepeatOff = 0,
    SpaceWarpRepeatMirror,
} SpaceWarpRepeatMode;

// The solid the folded point is measured against (Model/BaseShape, baseShapeDistance()).
// Only read with the extendedStack function constant on; without it the shader measures a
// plain box of `size`, exactly as before step 11b.
typedef struct {
    BaseShapeKind kind;
    float size;       // box half-side, cylinder radius, ring radius, slab half-width, sphere radius
    float thickness;  // cylinder half-height, ring tube radius, slab half-thickness
    float rounding;   // edge rounding (bevelled box: the flat cut), capped by the shader
} BaseShapeUniforms;

// Where the finished fractal stands in the world (Model/Placement, step 23c). A world point p
// is p_fractal = toFractal × (p − position) in the fractal's own space, and a distance found
// there times size is the world's. Unplaced: the identity, the origin and 1, which change no
// float, so the picture is bit for bit the one from before 23c.
typedef struct {
    simd_float3x3 toFractal;  // Rᵀ / size
    simd_float3 position;     // the fractal's middle
    float size;
} PlacementUniforms;

// The fractal's settings other than the plane count (a function constant), which change values
// in the formula without changing the fold loop's structure. Only DistanceEstimate.h reads the
// fields, and Placement.h `placement`; everything else passes the struct through unopened.
typedef struct {
    simd_float4 planes[MaxFoldPlanes];   // xyz: unit normal, w: signed offset; only the first FoldPlaneCount are used
    // Iteration i's pre-transform rotation: the pre-transform's angles + i × the rotation step,
    // built on the CPU so the GPU needs no sines. All equal when there's no step.
    simd_float3x3 preRotations[MaxIterations];
    simd_float3 preShift;                // after the pre-rotation, before the folds
    FractalTransformUniforms postTransform;  // after the folds
    simd_float3 shiftBetweenFolds;       // between the two folds, when foldsTwice
    simd_float3 centre;                  // the point each iteration scales about
    float scale;                         // enlargement per iteration, 1 or more
    uint32_t foldPasses;                 // 1…MaxFoldPasses runs through the planes per fold
    uint32_t foldsTwice;                 // 1: fold, shift between, fold again
    BaseShapeUniforms shape;
    // A morph towards a second base shape (Model/ShapeMorph, step 12b): the distance is
    // (1 − morphAmount) × shape's + morphAmount × morphShape's. 0 is no morph, and then
    // morphShape is never read. Both only with the extendedStack function constant on.
    BaseShapeUniforms morphShape;
    float morphAmount;
    PlacementUniforms placement;  // not the formula's: only Placement.h reads it
    // Box and sphere folds (Model/Fractal, step 47a), after the planes in every iteration. Read
    // only with the boxAndSphereFolds function constant on.
    uint32_t boxFold;             // 1: fold back at the faces of a cube of half-side boxFoldLimit
    float boxFoldLimit;
    uint32_t sphereFold;          // 1: turn space inside out within sphereOuterRadius
    float sphereInnerRadius;      // inside this the sphere fold scales by a constant instead
    float sphereOuterRadius;
    // Smooth mirror crease radius (Model/Fractal, step 53). 0 keeps exact hard mirror folds;
    // sits at offset 1332.
    float foldSmoothness;
    // Optional post-iteration cutout in fractal space (Model/Cutout, step 54): CutoutOff leaves
    // distanceEstimate() untouched. Always populated so every Cutout setting reaches the GPU.
    CutoutKind cutoutKind;
    simd_float4 cutoutPlane;   // xyz: unit normal (kept: dot(p, n) <= w), w: offset
    simd_float4 cutoutSphere;  // xyz: centre, w: radius (kept: |p - c| >= w)
    // Optional 4D KIFS extension and 3D slice (Model/Slice4D, step 55). Always populated so every
    // Slice4D setting reaches the GPU. Only a kernel compiled for a 4D slice reads them
    // (FunctionConstantSlice4D); sliceParams4D.w is the model's switch, which no shader reads.
    simd_float4x4 sliceRotation4D;  // orthogonal 4x4 matrix R_zw * R_yw * R_xw
    simd_float4 foldAxis4D;         // xyz: unit axis normalize(centre), w: centreW
    simd_float4 sliceParams4D;      // x: sliceW, y: cos(foldAngle), z: sin(foldAngle), w: enabled (0 or 1)
    // Conditional-Z Menger fold and interleaved mid-fold transforms (step 59).
    uint32_t mengerFold;            // 1: apply conditional-Z Menger mirror after scaling
    float mengerOffset;             // 0…1: Z-mirror position along (scale − 1) · centre.z (0.5 = classic Menger3)
    uint32_t midFoldSplit;          // 0: repeat all planes; 1..<foldPlaneCount: split planes around mid-fold transform
    uint32_t hasMidFoldRotation;    // 1: apply midFoldRotation before shiftBetweenFolds
    simd_float3x3 midFoldRotation;  // rotation matrix between fold passes or subsets
    // Per-iteration fold & scale schedule (Model/IterationSchedule, step 59).
    uint32_t scheduleEnabled;       // 1: switch to detail recipe at scheduleStart
    uint32_t scheduleStart;         // first 0-based iteration using the detail recipe
    uint32_t schedulePlaneCount;    // 0: reuse main planes; 3 or 6: use schedulePlanes[0..<schedulePlaneCount]
    uint32_t scheduleFoldPasses;    // 1…MaxFoldPasses for detail planes
    float scheduleScale;            // detail iteration scale factor
    uint32_t scheduleMengerFold;    // 1: Menger Z-fold in detail iterations
    uint32_t scheduleBoxFold;       // 1: box fold in detail iterations
    uint32_t scheduleSphereFold;    // 1: sphere fold in detail iterations
    simd_float3 scheduleCentre;     // detail iteration scaling centre
    simd_float4 schedulePlanes[MaxFoldPlanes];  // detail symmetry mirror planes (xyz normal, w = 0)
    // Pre-iteration space warps & infinite spatial mirroring/tiling (Model/SpaceWarp, step 60).
    uint32_t warpInversionEnabled;       // 1: off-center sphere inversion active
    uint32_t warpAxis;                   // primary axis for Twist & Bend (0 = x, 1 = y, 2 = z)
    SpaceWarpRepeatMode warpRepeatMode;  // Off or Mirror (triangle-wave)
    uint32_t warpRepeatAxes;             // bitmask of repeated axes (1 = x, 2 = y, 4 = z)
    simd_float4 warpInversionSphere;     // xyz: inversion center, w: inversion radius
    simd_float4 warpParams;              // x: twist (rad/unit), y: bend (rad/unit), z: maxMarchDistance, w: unused
    simd_float3 warpRepeatSpacing;       // cell spacing along x, y, z
    // Precomputed on the CPU once per frame (Model/Fractal): single source of truth for bounds,
    // eliminating per-step GPU bounding loops under Space Warp.
    float unwarpedBoundingRadius;        // finite core radius before Space Warp
    float boundingRadius;                // finite bounding sphere radius (single-cell radius when unbounded)
    uint32_t isUnbounded;                // 1: infinite repetition or unbounded sphere inversion
    uint32_t iterations;                 // 0…MaxIterations fractal fold iterations
} FractalUniforms;

// The most extra lights beside the sun (step 23a). Lighting.maxExtraLights must agree. A plain
// loop to LightingUniforms.lightCount, not a function constant: see docs/features/lights.md, Decisions, for the cost.
#define MaxExtraLights 3

// Model/Light.Kind.
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    LightKindDirectional = 0,  // infinitely far, like the sun
    LightKindHeadlight = 1,    // a point at the camera or carried ahead of it
    LightKindLocal = 2,        // a free-standing 3D sphere/point light in world space
} LightKind;

// One extra light (Model/Light), brightness folded into the colour.
typedef struct {
    simd_float3 direction;   // directional: unit vector towards its centre; headlight/local: world position
    simd_float3 light;       // colour × brightness: what a surface facing it receives (headlight/local:
                             // at referenceDistance, in the beam)
    simd_float3 axis;        // headlight & local: the way its beam points (the camera's forward;
                             // from a local bulb to its aim), unit
    float cosRadius;         // directional: cos of its angular radius; 1 is a point
    float referenceDistance; // headlight: camera's orbit distance; local: its saved reference distance, in world units
    LightKind kind;
    float beamCosOuter;      // headlight & local: cos of the angle from `axis` where the beam ends…
    float beamCosInner;      // …and where its fade starts. Both below −1: no beam, all round
    float falloff;           // headlight & local: 1 is inverse square, 0 no fading with distance
    float bulbRadius;        // headlight & local: bulb's radius in world units; 0 is a point
} ExtraLightUniforms;

// What the ground is (step 24, Ground.h).
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    GroundModeOff = 0,
    GroundModeMatte,       // a matte surface: lit, shadowed, bouncing its colour onto the shape
    GroundModeShiny,       // the same with a shine (step 30b): `roughness` and `metal`, through Gloss.h
} GroundMode;

// The pattern of the ground's ripples (step 30c, Ground.h).
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    GroundRippleWaves = 0,  // wave trains running one way, as wind raises on a lake
    GroundRippleRings,      // circles spreading from under the fractal
    GroundRippleChoppy,     // an irregular, hammered surface
} GroundRipple;

// A level ground under the fractal (Model/Ground, step 24): the plane y = height, seen from
// above only. Off (the default) changes no float: every ground test is skipped.
typedef struct {
    simd_float3 colour;   // reflectance, 0…1 per channel
    simd_float2 centre;   // x, z of a disc's middle: under the fractal's placement
    float height;         // world y of the plane
    float radius;         // a disc's radius; 0 is endless
    GroundMode mode;
    float amount;         // 0…1: below 1 (dissolving during a blend) a ray passes with chance 1 − amount
    float roughness;      // GroundModeShiny only: 1 matte … 0 polished, as MaterialUniforms.roughness
    float metal;          // GroundModeShiny only: 0 … 1, as MaterialUniforms.metal
    float ripples;        // how steep the ripples are (their slope, root mean square); 0 is flat
    float rippleSize;     // the longest wave's length in world units
    GroundRipple ripplePattern;
    float rippleAngle;    // wind direction in radians (0 runs along +x) for Waves & Choppy (step 66b)
    float ripplePhase;    // water drift in wave cycles (keyframeable on Timeline; 0 is static)
    float edgeFade;       // a disc's rim dissolves over this share of its radius (step 86); 0 is a hard edge
} GroundUniforms;

// Distance fog (Model/Fog, step 25a, Fog.h): thickest at `height`, thinning above it.
// Density 0 (the default) is off and changes no float.
typedef struct {
    float density;     // per world unit at `height`: light crossing s units keeps exp(−density · s)
    float falloff;     // how fast it thins with height: density · exp(−falloff · (y − height)); 0 is even
    float height;      // world y where it is `density` thick: the ground's height
    float scatter;     // 0: picture fog only; 0…1: volumetric single-scattering strength (step 67a)
    float anisotropy;  // Henyey–Greenstein g in −0.8…0.95: forward vs. back scattering
    float start;       // world units along a camera ray before the fog begins (step 87); 0 is at the lens
} FogUniforms;

// The light (Model/Lighting), with brightness folded into the colours.
typedef struct {
    simd_float3 sunDirection;  // unit vector towards the sun's centre
    simd_float3 sunLight;      // colour × brightness: what a surface facing the sun receives
    simd_float3 skyHorizon;    // colour × brightness, below the horizon (half at it)
    simd_float3 skyZenith;     // colour × brightness, straight up
    float sunCosRadius;        // cos of the sun's angular radius; 1 is a point sun
    uint32_t bounces;          // 1…MaxBounces surfaces per path
    uint32_t lightCount;       // how many of `lights` are in use, 0…MaxExtraLights
    ExtraLightUniforms lights[MaxExtraLights];
    GroundUniforms ground;     // with the light, because shadow rays must test it too
    float haloStrength;        // the sun's halo at its middle, × sunLight (0.08 is the reference's); 0 is off
    float haloPower;           // halo = haloStrength · sunLight · cos(angle from the sun)^haloPower
    FogUniforms fog;
    // Master scale for all self-emitting surfaces (step 65a); 1 leaves emission as set, 0 mutes it.
    float emissiveMultiplier;
    // Decoupled backdrop (step 65a): 1 makes camera rays and fog see `backgroundHorizon`/`backgroundZenith`
    // while bounce rays still see the illumination sky (`skyHorizon`/`skyZenith`).
    uint32_t separateBackground;
    simd_float3 backgroundHorizon;  // colour × brightness, below the horizon
    simd_float3 backgroundZenith;   // colour × brightness, straight up
    // The sky below the horizon (step 85): `skyBelow.xyz` is its colour × the sky's brightness,
    // `skyBelow.w` how far the sky is taken towards it there; 0 leaves the sky as it was.
    simd_float4 skyBelow;
    // A pool of light as the separate backdrop (step 85): `xyz` is the unit direction of its
    // middle (from the camera through the shape's middle), `w` is 1 / the tangent of the angle
    // at which it is half way from `backgroundZenith` (its centre) to `backgroundHorizon`.
    simd_float4 backgroundPool;
    float backgroundRadial;         // 0: the fade from below to above; 1: the pool; between: a blend's mix
    // The fog's own colour (step 87): `xyz` is its colour × its brightness, `w` how far the fog
    // is taken towards it from the visible background's colour; 0 leaves the fog as it was.
    simd_float4 fogTint;
} LightingUniforms;

// The most colours a gradient can hold (step 13b, raised to 8 in step 70b-1).
// Material.gradientColourCount must agree.
#define MaxGradientColours 8

// Gradient transition curves (Model/Material.GradientCurve, step 70b-1), in the same order.
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    GradientCurveSmooth = 0,
    GradientCurveLinear,
    GradientCurveStep,
} GradientCurve;

// Structural gradient drivers (Model/Material.GradientSource, steps 50, 64a), in the same order.
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    GradientDriverOrbit = 0,
    GradientDriverCavity,
    GradientDriverCrease,
    GradientDriverCurvature,
    GradientDriverRim,
    GradientDriverStrata,
    GradientDriverRadial,
    GradientDriverVeining,
} GradientDriver;

// Procedural micro-surface bump patterns (Model/Material.BumpPattern, step 66b), in the same order.
typedef enum __attribute__((enum_extensibility(closed))) : uint32_t {
    BumpPatternGrain = 0,
    BumpPatternPores,
    BumpPatternStrata,
    BumpPatternGrooves,
} BumpPattern;

// One decoupled structural driver for Roughness, Metal, Coat, or Emission (Model/MaterialDriver, step 64b).
typedef struct {
    uint32_t enabled;       // 0: off, 1: active
    GradientDriver source;  // which structural/spatial driver to evaluate
    float rangeMin;         // driver value mapped to `low`
    float rangeMax;         // driver value mapped to `high` (`rangeMax < rangeMin` inverts)
    float low;              // output value at `rangeMin`
    float high;             // output value at `rangeMax`
} MaterialDriverUniforms;

// The surface (Model/Material): colours are reflectance, 0…1 per channel.
// surfaceColour() in PathTracer.h evaluates the Oklab gradient, top slope tint, decoupled material
// drivers, Material Mask, and Cut Face override; Gloss.h reflects.
typedef struct {
    simd_float3 top;    // blended in on upward-facing surfaces
    float slopeStart;   // normal.y (cos of the tilt from up) where the top colour begins…
    float slopeFull;    // …and where it reaches full strength
    float slopeAmount;  // 0…1: how much top colour at full strength
    simd_float3 gradient[MaxGradientColours];  // the gradient's colours in Oklab (blended there)
    int gradientCount;      // how many of them the ramp uses, 2…MaxGradientColours
    float gradientRepeat;   // ramp loops per unit of the driver value
    float gradientOffset;   // slides the ramp along, 0…1
    float roughness;        // 1: matte … 0: polished (the slider's value; GGX's α is its square)
    float metal;            // 0: a colourless shine over the colour … 1: the reflection takes the colour
    float glitterSpread;    // how much a highlight widens per unit of the surface's bend within a pixel; 0: not at all
    float coat;             // 0: no clear coat … 1: a full one (Gloss.h, coatAt())
    float coatRoughness;    // the coat's own, 0 polished … 1 dull
    // Emissive surface colours (step 50): brightness per gradient colour. 0 is off.
    // `hasEmission` is 0 when no active colour or driver emits, so non-emissive scenes skip the
    // emission path completely.
    int hasEmission;
    float gradientEmission[MaxGradientColours];
    // Structural gradient driver(s) and Clamp range windowing (steps 50, 64a).
    // Two driver slots support smooth crossfades between any pair of drivers (`gradientSourceMix` in 0…1).
    GradientDriver gradientSourceA;
    GradientDriver gradientSourceB;
    float gradientSourceMix;
    uint32_t gradientClamp;  // 0: Wrap (Repeat & Offset), 1: Clamp (Min…Max window without looping)
    float gradientMin;
    float gradientMax;
    // True Geode Cutout (Cut Face override) & decoupled material drivers (step 64b).
    simd_float3 cutFaceColour;        // linear reflectance of the solid cut face
    simd_float3 emissionDriverColour; // linear emission tint for `emissionDriver`
    uint32_t cutFaceEnabled;          // 0: off, 1: override hits on the Cutout surface
    float cutFaceAmount;              // 0…1 crossfade weight (always 1 except mid-blend)
    float cutFaceColourAmount;        // 0: keep interior bands (agate), 1: solid `cutFaceColour`
    float cutFaceRoughness;
    float cutFaceMetal;
    float cutFaceCoat;
    float cutFaceEmission;
    uint32_t hasMaterialDrivers;      // 1 if any of the four material drivers below, or the mask, is on
    MaterialDriverUniforms roughnessDriver;
    MaterialDriverUniforms metalDriver;
    MaterialDriverUniforms coatDriver;
    MaterialDriverUniforms emissionDriver;
    // Procedural micro-surface bump, velvet/mineral sheen, and thin-edge translucency (step 66b).
    simd_float3 sheenColour;
    simd_float3 translucencyColour;
    float bump;               // 0: off
    float bumpSize;           // fractal-space feature size
    BumpPattern bumpPattern;
    float sheen;              // 0: off
    float sheenRoughness;     // 0: tight rim … 1: broad mineral bloom
    float translucency;       // 0: off
    float translucencyDepth;  // fractal-space 2-probe thickness reach
    // Refractive glass / crystal and volumetric subsurface scattering (step 67b).
    float transmission;       // 0: off; 0…1 dielectric transmission
    simd_float3 subsurfaceColour;  // linear scatter tint for volumetric SSS
    float ior;                // index of refraction (1.0…2.5)
    float absorptionDepth;    // Beer–Lambert absorption depth in fractal units
    float subsurface;         // 0: off; 0…1 volumetric random-walk SSS
    float subsurfaceDepth;    // scatter mean free path in fractal units
    // Interactive gradient ramp stop positions, per-segment midpoints, and curve (step 70b-1).
    float gradientPosition[MaxGradientColours];
    float gradientMidpoint[MaxGradientColours];
    GradientCurve gradientCurve;
    uint32_t gradientIsUniform;  // 1: evenly spaced, 0.5 midpoints, Smooth curve (exact fast path)
    // The Material Mask (Model/MaterialMask, step 70e-1): an accent finish where `maskSource`'s
    // value falls between `maskLow` and `maskHigh` (maskWeight() in PathTracer.h).
    uint32_t maskEnabled;       // 0: off
    GradientDriver maskSource;
    simd_float3 maskTint;       // linear reflectance of the accent's own colour
    float maskLow;              // the band's edges, as values of the source
    float maskHigh;
    float maskFeather;          // how far in from each edge the accent reaches full strength; 0: sharp
    float maskRoughness;        // the accent's finish; the base is `roughness`, `metal`, `coat`
    float maskMetal;
    float maskCoat;
    float maskBump;             // the accent's Micro-bump amount; the base is `bump`
    float maskTintAmount;       // 0: the surface's own colour … 1: all `maskTint`
    uint32_t maskSetsBump;      // 1: `maskBump` differs from `bump`, so the amount is found per hit
    // Henyey–Greenstein g for scattering inside the solid (step 89). 0: even, the lines and
    // pictures from before it; up to 0.9: mostly straight on.
    float subsurfaceAnisotropy;
} MaterialUniforms;

#endif
