import Foundation
import Testing
@testable import Foldscape

/// Spline Curve Editor (step 57b): cubic Bézier timing evaluation, JSON omission/round-trip/clamping
/// of optional handles, `Smooth Tangents`, `Init Keys [0,1]`, `CurveParameter` catalog/unrolling,
/// and `AppState` 2D drag/handle/undo behavior.
@Suite(.tags(.model))
nonisolated struct CurveEditorTests {
    // MARK: Cubic Bézier timing

    @Test func cubicBezierEvaluationHitsEndsIsMonotonicAndMatchesLinearDiagonal() {
        let linear = CurveHandle.steady
        let ease = CurveHandle.ease

        // Endpoints are always exact and the straight diagonal equals u.
        for u in stride(from: 0.0, through: 1.0, by: 0.1) {
            #expect(abs(CurveHandle.evaluate(u: u, outHandle: linear, inHandle: linear) - u) < 1e-12)
        }

        // Symmetric S-curve: slow start, exact 0.5 midpoint, slow finish, strictly monotonic.
        #expect(abs(CurveHandle.evaluate(u: 0.5, outHandle: ease, inHandle: ease) - 0.5) < 1e-9)
        #expect(CurveHandle.evaluate(u: 0.15, outHandle: ease, inHandle: ease) < 0.15)
        #expect(CurveHandle.evaluate(u: 0.85, outHandle: ease, inHandle: ease) > 0.85)

        // Extreme steep-start and degenerate corner handles stay monotonic and finite in 0...1.
        let pairs: [(CurveHandle, CurveHandle)] = [
            (ease, ease),
            (CurveHandle(dx: 0, dy: 1), CurveHandle(dx: 1, dy: 0)),
            (CurveHandle(dx: 0, dy: 0), CurveHandle(dx: 0, dy: 0)),
            (CurveHandle(dx: 1, dy: 0), CurveHandle(dx: 1, dy: 0)),
            (CurveHandle(dx: 0.2, dy: 0.8), CurveHandle(dx: 0.7, dy: 0.1)),
        ]
        for (outH, inH) in pairs {
            var prev = -1.0
            for step in 0...20 {
                let u = Double(step) / 20.0
                let t = CurveHandle.evaluate(u: u, outHandle: outH, inHandle: inH)
                #expect(t.isFinite && t >= 0 && t <= 1)
                #expect(t >= prev - 1e-12)
                prev = t
            }
            #expect(CurveHandle.evaluate(u: 0, outHandle: outH, inHandle: inH) == 0)
            #expect(CurveHandle.evaluate(u: 1, outHandle: outH, inHandle: inH) == 1)
        }
    }

    @Test func legacyEasingsStayBitIdenticalAndCustomHandlesShapeBlend() {
        for u in [0.0, 0.15, 0.5, 0.85, 1.0] {
            #expect(Timeline.shaped(u, leaving: .steady, arriving: .steady) == u)
            #expect(Timeline.shaped(u, leaving: .ease, arriving: .steady) == u * u)
            #expect(Timeline.shaped(u, leaving: .steady, arriving: .ease) == 1 - (1 - u) * (1 - u))
            #expect(Timeline.shaped(u, leaving: .ease, arriving: .ease) == u * u * (3 - 2 * u))
        }
        // Hold ignores custom outgoing handles and stays at 0 until u == 1.
        #expect(Timeline.shaped(0.95, leaving: .hold, arriving: .steady,
                                outHandle: CurveHandle(dx: 0.2, dy: 0.9), inHandle: nil) == 0)
        // A steep outgoing handle pulls early progress well above linear.
        let fastStart = Timeline.shaped(0.25, leaving: .steady, arriving: .steady,
                                        outHandle: CurveHandle(dx: 0.1, dy: 0.9), inHandle: nil)
        #expect(fastStart > 0.5)
    }

    // MARK: Serialization & Clamping

    @Test func handlesOmitFromJSONWhenDefaultAndRoundTripAndClampWhenPresent() throws {
        var plain = Timeline()
        var b = SceneModel()
        b.fractal.scale = 2.0
        plain.addKey(SceneModel(), at: 0, in: [.shape])
        plain.addKey(b, at: 4, in: [.shape])

        let plainJSON = String(decoding: try JSONEncoder().encode(plain), as: UTF8.self)
        #expect(plainJSON.contains("inHandle") == false)
        #expect(plainJSON.contains("outHandle") == false)

        // Set custom handles on the segment and round-trip through JSON.
        var custom = plain
        let k0 = custom.track(.shape).keys[0].id
        let k1 = custom.track(.shape).keys[1].id
        let outH = CurveHandle(dx: 0.2, dy: 0.75)
        let inH = CurveHandle(dx: 0.4, dy: 0.1)
        let setOut = custom.setHandles(ofKeyID: k0, in: .shape, outHandle: .some(outH))
        let setIn = custom.setHandles(ofKeyID: k1, in: .shape, inHandle: .some(inH))
        #expect(setOut)
        #expect(setIn)

        let encoded = try JSONEncoder().encode(custom)
        let decoded = try JSONDecoder().decode(Timeline.self, from: encoded)
        #expect(decoded.track(.shape).keys[0].outHandle == outH)
        #expect(decoded.track(.shape).keys[0].inHandle == nil)
        #expect(decoded.track(.shape).keys[1].inHandle == inH)
        #expect(decoded.track(.shape).keys[1].outHandle == nil)

        // Setting a standard easing resets custom handles back to nil.
        var reset = decoded
        reset.setEasing(.ease, ofMomentAt: 0, in: [.shape])
        #expect(reset.track(.shape).keys[0].outHandle == nil)

        // Out-of-range and boundary handles clamp cleanly.
        var dirty = custom
        dirty.updateTrack(.shape) { track in
            track.keys[0].inHandle = CurveHandle(dx: 0.5, dy: 0.5)   // illegal on first key
            track.keys[0].outHandle = CurveHandle(dx: -1.0, dy: 5.0) // out of 0...1
            track.keys[1].inHandle = CurveHandle(dx: .nan, dy: -0.2)
            track.keys[1].outHandle = CurveHandle(dx: 0.5, dy: 0.5)  // illegal on last key
        }
        let clamped = dirty.clamped()
        #expect(clamped.track(.shape).keys[0].inHandle == nil)
        #expect(clamped.track(.shape).keys[0].outHandle == CurveHandle(dx: 0, dy: 1))
        #expect(clamped.track(.shape).keys[1].inHandle == CurveHandle(dx: CurveHandle.defaultReach, dy: 0))
        #expect(clamped.track(.shape).keys[1].outHandle == nil)

        // Hold key drops its outgoing handle and clears the following key's dead incoming handle.
        var held = custom
        held.updateTrack(.shape) { track in
            track.keys[0].easing = .hold
            track.keys[0].outHandle = outH
            track.keys[1].inHandle = inH
        }
        let clampedHeld = held.clamped()
        #expect(clampedHeld.track(.shape).keys[0].outHandle == nil)
        #expect(clampedHeld.track(.shape).keys[1].inHandle == nil)
        #expect(clampedHeld.hasCustomHandles(at: 4, in: [.shape]) == false)

        var setHeld = custom
        setHeld.setEasing(.hold, ofMomentAt: 0, in: [.shape])
        #expect(setHeld.track(.shape).keys[0].outHandle == nil)
        #expect(setHeld.track(.shape).keys[1].inHandle == nil)
    }

    // MARK: Smooth Tangents

    @Test func smoothTangentsCreatesOvershootFreeContinuousSlopesAndFlattensPeaks() throws {
        let scaleParam = try #require(CurveParameter.parameter(id: "fractal.scale"))

        // 1. Monotonic 3-key ramp: continuous C1 slope across the middle key (left slope ≈ right slope).
        var ramp = Timeline(length: 6)
        var s0 = SceneModel(); s0.fractal.scale = 1.2
        var s1 = SceneModel(); s1.fractal.scale = 1.6
        var s2 = SceneModel(); s2.fractal.scale = 2.8
        ramp.addKey(s0, at: 0, in: [.shape])
        ramp.addKey(s1, at: 2, in: [.shape])
        ramp.addKey(s2, at: 6, in: [.shape])

        let smoothedRamp = ramp.smoothTangents(for: scaleParam)
        #expect(smoothedRamp)
        let midKey = ramp.track(.shape).keys[1]
        #expect(midKey.inHandle != nil && midKey.outHandle != nil)
        #expect(try #require(midKey.inHandle).dy > 0)
        #expect(try #require(midKey.outHandle).dy > 0)

        let eps = 1e-4
        let vBefore = ramp.scene(at: 2 - eps, over: SceneModel()).fractal.scale
        let vAt = ramp.scene(at: 2, over: SceneModel()).fractal.scale
        let vAfter = ramp.scene(at: 2 + eps, over: SceneModel()).fractal.scale
        let leftSlope = (vAt - vBefore) / eps
        let rightSlope = (vAfter - vAt) / eps
        #expect(abs(leftSlope - rightSlope) < 1e-3, "expected C1 continuity at middle key: left=\(leftSlope), right=\(rightSlope)")

        // 2. Peak 3-key curve: flattens at the peak (dy == 0) and never overshoots 2.8.
        var peak = Timeline(length: 6)
        var p0 = SceneModel(); p0.fractal.scale = 1.2
        var p1 = SceneModel(); p1.fractal.scale = 2.8
        var p2 = SceneModel(); p2.fractal.scale = 1.4
        peak.addKey(p0, at: 0, in: [.shape])
        peak.addKey(p1, at: 3, in: [.shape])
        peak.addKey(p2, at: 6, in: [.shape])

        let smoothedPeak = peak.smoothTangents(for: scaleParam)
        #expect(smoothedPeak)
        #expect(peak.track(.shape).keys[1].inHandle?.dy == 0)
        #expect(peak.track(.shape).keys[1].outHandle?.dy == 0)
        for t in stride(from: 0.0, through: 6.0, by: 0.25) {
            let v = peak.scene(at: t, over: SceneModel()).fractal.scale
            #expect(v <= 2.8 + 1e-9 && v >= 1.2 - 1e-9)
        }

        // 3. Hold segment is left alone (no outgoing handle on the Hold key, no incoming on next)
        // while subsequent non-Hold segments still get smoothed.
        var held = Timeline(length: 6)
        held.addKey(p0, at: 0, in: [.shape], easing: .hold)
        held.addKey(p1, at: 3, in: [.shape], easing: .steady)
        held.addKey(p2, at: 6, in: [.shape], easing: .steady)
        let smoothedHeld = held.smoothTangents(for: scaleParam)
        #expect(smoothedHeld)
        #expect(held.track(.shape).keys[0].outHandle == nil)
        #expect(held.track(.shape).keys[1].inHandle == nil)
        #expect(held.track(.shape).keys[1].outHandle != nil)

        // 4. Smooth Camera track (3+ keys, `cameraPath == .smooth`): `smoothTangents` must preserve
        // `MonotoneCubic`'s C1 slope continuity across interior keys with unequal segment speeds
        // instead of double-easing and creating a velocity kink.
        let distParam = try #require(CurveParameter.parameter(id: "camera.distance"))
        var camRamp = Timeline(length: 6)
        camRamp.cameraPath = .smooth
        var c0 = SceneModel(); c0.camera.distance = 2.0; c0.camera.yaw = 0
        var c1 = SceneModel(); c1.camera.distance = 3.0; c1.camera.yaw = 20
        var c2 = SceneModel(); c2.camera.distance = 9.0; c2.camera.yaw = 140
        camRamp.addKey(c0, at: 0, in: [.camera])
        camRamp.addKey(c1, at: 2, in: [.camera])
        camRamp.addKey(c2, at: 6, in: [.camera])

        let didSmoothCam = camRamp.smoothTangents(for: distParam)
        #expect(didSmoothCam)
        let camBefore = camRamp.scene(at: 2 - eps, over: SceneModel()).camera
        let camAt = camRamp.scene(at: 2, over: SceneModel()).camera
        let camAfter = camRamp.scene(at: 2 + eps, over: SceneModel()).camera
        let distLeft = (camAt.distance - camBefore.distance) / eps
        let distRight = (camAfter.distance - camAt.distance) / eps
        #expect(abs(distLeft - distRight) < 1e-2,
                "smooth Camera distance kinked at middle key: left=\(distLeft), right=\(distRight)")
        let yawLeft = (camAt.yaw - camBefore.yaw) / eps
        let yawRight = (camAfter.yaw - camAt.yaw) / eps
        #expect(abs(yawLeft - yawRight) < 1e-1,
                "smooth Camera yaw kinked at middle key: left=\(yawLeft), right=\(yawRight)")
    }

    // MARK: Init Keys [0,1]

    @Test func initKeysAddsStartAndEndPreservingMiddleKeysAndCurrentValues() {
        var live = SceneModel()
        live.fractal.scale = 2.25

        var timeline = Timeline(length: 8)
        #expect(timeline.canInitKeys(for: .shape))
        let didInit = timeline.initKeys(for: .shape, over: live)
        #expect(didInit)

        let keys = timeline.track(.shape).keys
        #expect(keys.count == 2)
        #expect(keys[0].time == 0)
        #expect(keys[1].time == 8)
        #expect(keys[0].scene.fractal.scale == 2.25)
        #expect(keys[1].scene.fractal.scale == 2.25)
        #expect(timeline.canInitKeys(for: .shape) == false)
        let didInitAgain = timeline.initKeys(for: .shape, over: live)
        #expect(didInitAgain == false)

        // Preserves an existing middle key while filling missing start and end.
        var withMiddle = Timeline(length: 8)
        var mid = SceneModel(); mid.fractal.scale = 1.8
        withMiddle.addKey(mid, at: 4, in: [.shape])
        let didInitMiddle = withMiddle.initKeys(for: .shape, over: live)
        #expect(didInitMiddle)
        let three = withMiddle.track(.shape).keys
        #expect(three.count == 3)
        #expect(three.map(\.time) == [0, 4, 8])
        #expect(three[1].scene.fractal.scale == 1.8)
    }

    // MARK: CurveParameter & CurvePlot

    /// An extra light on one key only fades in from nothing when played (`Lighting.blend`), so the
    /// curve must start from brightness 0 at the key without it, hold the light's other values there
    /// at the nearest real key's, mark that key absent, and smooth from those values, not from
    /// `Light()`'s defaults (Batch B fresh-eyes review bug).
    @Test func absentExtraLightPlotsAsFadedAndHeldNotAsDefaultLight() throws {
        try aSkySwitchedOffPlotsAtNothing()

        let brightness = try #require(CurveParameter.parameter(id: "lights[0].brightness"))
        let azimuth = try #require(CurveParameter.parameter(id: "lights[0].azimuth"))

        var timeline = Timeline(length: 4)
        var lit = SceneModel()
        var light = Light()
        light.brightness = 2
        light.azimuth = 70
        lit.lighting.lights = [light]
        timeline.addKey(SceneModel(), at: 0, in: [.lights])
        timeline.addKey(lit, at: 2, in: [.lights])
        timeline.addKey(lit, at: 4, in: [.lights])

        let brightnessPlot = timeline.curvePlot(for: brightness, over: SceneModel())
        #expect(brightnessPlot.keys.map(\.value) == [0, 2, 2])
        #expect(brightnessPlot.keys.map(\.isAbsent) == [true, false, false])
        // The plotted curve rises from 0 without first dropping from a phantom full brightness.
        let firstSegment = brightnessPlot.samples.filter { $0.time <= 2 }
        for (before, after) in zip(firstSegment, firstSegment.dropFirst()) {
            #expect(after.value >= before.value - 1e-9, "curve dips at t=\(after.time)")
        }

        let azimuthPlot = timeline.curvePlot(for: azimuth, over: SceneModel())
        #expect(azimuthPlot.keys.map(\.value) == [70, 70, 70])

        // Smooth Tangents computes its slopes from these values.
        #expect(timeline.unrolledValues(for: brightness, in: timeline.track(.lights)) == [0, 2, 2])

        // Dragging the absent key's dot changes nothing: there is no light to edit.
        let absentID = timeline.track(.lights).keys[0].id
        #expect(timeline.setKeyValue(5, of: brightness, keyID: absentID) == false)
    }

    /// The same for a key with the sky switched off (step 71b-2b): the blend fades the sky to
    /// nothing there, so the curve ends at 0 with the key marked, not at its stored brightness,
    /// which showed as a jump at the key.
    private func aSkySwitchedOffPlotsAtNothing() throws {
        let brightness = try #require(CurveParameter.parameter(id: "skyBrightness"))
        var timeline = Timeline(length: 4)
        var lit = SceneModel(), off = SceneModel()
        lit.lighting.skyBrightness = 2
        off.lighting.skyBrightness = 4
        off.lighting.skyIsOn = false
        timeline.addKey(lit, at: 0, in: [.sky])
        timeline.addKey(off, at: 2, in: [.sky])
        timeline.addKey(off, at: 4, in: [.sky])

        let plot = timeline.curvePlot(for: brightness, over: SceneModel())
        #expect(plot.keys.map(\.value) == [2, 0, 0])
        #expect(plot.keys.map(\.isAbsent) == [false, true, true])
        let rises = zip(plot.samples, plot.samples.dropFirst()).count { $1.value > $0.value + 1e-9 }
        #expect(rises == 0, "the curve only falls, to stay at 0")
    }

    /// The same for the sun and for an extra light switched off at a key (step 71b-1's blend
    /// fades each to nothing there): the brightness curve falls to 0 and stays, where it used
    /// to drop and then leap to the key's stored brightness, a value the picture never shows.
    @Test func aSunOrLightSwitchedOffPlotsAtNothing() throws {
        var lit = SceneModel(), off = SceneModel()
        lit.lighting.sunBrightness = 2
        off.lighting.sunBrightness = 4
        off.lighting.sunIsOn = false
        var bulb = Light()
        bulb.brightness = 2
        lit.lighting.lights = [bulb]
        bulb.brightness = 4
        bulb.isOn = false
        off.lighting.lights = [bulb]

        var timeline = Timeline(length: 4)
        timeline.addKey(lit, at: 0, in: [.lights])
        timeline.addKey(off, at: 2, in: [.lights])
        timeline.addKey(off, at: 4, in: [.lights])

        for id in ["sunBrightness", "lights[0].brightness"] {
            let brightness = try #require(CurveParameter.parameter(id: id))
            let plot = timeline.curvePlot(for: brightness, over: SceneModel())
            #expect(plot.keys.map(\.value) == [2, 0, 0], "\(id)")
            #expect(plot.keys.map(\.isAbsent) == [false, true, true], "\(id)")
            let rises = zip(plot.samples, plot.samples.dropFirst()).count { $1.value > $0.value + 1e-9 }
            #expect(rises == 0, "\(id): the curve only falls, to stay at 0")
        }

        // A light that is off still has a direction, and its curve keeps the stored one.
        let azimuth = try #require(CurveParameter.parameter(id: "lights[0].azimuth"))
        #expect(timeline.curvePlot(for: azimuth, over: SceneModel()).keys.map(\.isAbsent) == [false, false, false])
    }

    /// A flat curve outside its setting's usual span is drawn on an axis as tall as that span,
    /// centered on the value. The axis used to be at least ±0.5 in the model's units, which for
    /// a fraction shown as a percentage is ±50 points: Aperture typed to 12 % sat on a line
    /// between −38 % and 62 %.
    @Test func aFlatCurvePastItsUsualSpanKeepsThatSpansHeight() throws {
        for id in ["lens.aperture", "post.chromaticAberration", "post.grain", "sunBrightness", "sunElevation"] {
            let parameter = try #require(CurveParameter.parameter(id: id))
            let usual = parameter.defaultDisplayRange
            let height = usual.upperBound - usual.lowerBound
            #expect(!parameter.isLogarithmic, "\(id): the heights below are in model units")

            let inside = parameter.flatPlotSpan(around: usual.lowerBound + 0.25 * height)
            #expect(inside == usual, "\(id): a value inside the usual span shows that span")

            let anchor = usual.upperBound + 0.5 * height
            let past = parameter.flatPlotSpan(around: anchor)
            #expect(abs((past.upperBound - past.lowerBound) - height) < 1e-12 * max(1, height), "\(id)")
            #expect(abs(0.5 * (past.lowerBound + past.upperBound) - anchor) < 1e-12 * max(1, abs(anchor)), "\(id)")
        }
    }

    /// A key with fewer fold planes than another has no such offset: its dot is marked absent (drawn
    /// faded, moves in time only) and holds the nearest real key's value, not a made-up 0. Between
    /// two keys that both lack the plane the curve holds too.
    @Test func absentFoldPlanePlotsAsFadedAndHeldNotAsZero() throws {
        var more = SceneModel(), fewer = SceneModel()
        more.fractal.planes = [[1, 0, 0], [0, 1, 0], [0, 0, 1], [-1, 0, 0]].map { FoldPlane(normal: $0, offset: 0.4) }
        fewer.fractal.planes = Array(more.fractal.planes.prefix(3))
        let offset = try #require(CurveParameter.parameter(id: "fractal.planes[3].offset"))

        var timeline = Timeline(length: 6)
        timeline.addKey(fewer, at: 0, in: [.shape])
        timeline.addKey(fewer, at: 2, in: [.shape])
        timeline.addKey(more, at: 4, in: [.shape])
        timeline.addKey(more, at: 6, in: [.shape])

        let plot = timeline.curvePlot(for: offset, over: SceneModel())
        #expect(plot.keys.map(\.isAbsent) == [true, true, false, false])
        #expect(plot.keys.map(\.value) == [0.4, 0.4, 0.4, 0.4])
        // Every offset is 0.4, so nothing may pull the curve away from it.
        #expect(plot.samples.allSatisfy { abs($0.value - 0.4) < 1e-9 })
        // Smooth Tangents computes its slopes from these values.
        #expect(timeline.unrolledValues(for: offset, in: timeline.track(.shape)) == [0.4, 0.4, 0.4, 0.4])

        let absentID = timeline.track(.shape).keys[0].id
        #expect(timeline.setKeyValue(1, of: offset, keyID: absentID) == false)
    }

    @Test func curveParametersMatchSettingNamesAndDiscoverAnimatedTracks() throws {
        // Every standard parameter must match its TrackSetting track and have a SettingName entry.
        for param in CurveParameter.standard {
            let basePath = param.id.split(separator: "[").first.map(String.init) ?? param.id
            #expect(SettingName.named(basePath) != nil, "missing SettingName for \(param.id)")
            #expect(TrackSetting.track(of: basePath) == param.track, "wrong track for \(param.id)")
        }

        // Reverse coverage: every user-editable numeric SettingName must have a CurveParameter.
        // Values only a blend sets (fades): nothing to plot.
        let internalFades: Set<String> = ["fog.amount", "ground.amount", "material.cutFace.amount"]
        for entry in SettingName.all where !internalFades.contains(entry.path) {
            let concretePath = entry.path.replacingOccurrences(of: "#", with: "0")
            switch entry.style {
            case .number:
                #expect(CurveParameter.parameter(id: concretePath) != nil,
                        "missing CurveParameter for numeric setting \(entry.path)")
            case .xyz:
                for axis in 0..<3 {
                    #expect(CurveParameter.parameter(id: "\(concretePath)[\(axis)]") != nil,
                            "missing CurveParameter for xyz setting \(entry.path)[\(axis)]")
                }
            case .colour, .onOff, .choice, .count, .whole:
                break
            }
        }

        // `available(in:live:)` exposes per-stop gradient emissions.
        let availableDefault = Set(CurveParameter.available(in: Timeline(), live: SceneModel()).map(\.id))
        #expect(availableDefault.contains("material.gradientEmissions[0]"))

        // Only parameters blended via `Blend.logScale` should plot logarithmically.
        let logIDs = Set(CurveParameter.standard.filter(\.isLogarithmic).map(\.id))
        #expect(logIDs == ["camera.distance", "placement.size", "fractal.warp.maxMarchDistance",
                           "fog.distance", "ground.rippleSize", "backgroundRadialSize",
                           "material.bumpSize", "material.translucencyDepth",
                           "material.absorptionDepth", "material.subsurfaceDepth"])

        // Non-finite inputs never crash or write NaN into SceneModel or formatters.
        var safeScene = SceneModel()
        let iterParam = try #require(CurveParameter.parameter(id: "fractal.iterations"))
        let yawParam = try #require(CurveParameter.parameter(id: "camera.yaw"))
        iterParam.set(&safeScene, .nan)
        iterParam.set(&safeScene, .infinity)
        yawParam.set(&safeScene, .nan)
        #expect(safeScene.fractal.iterations == SceneModel().fractal.iterations)
        #expect(safeScene.camera.yaw.isFinite)
        #expect(iterParam.format(.nan) == "–")

        // Turntable 360° discovers camera.yaw as animated and unrolls its plot continuously by +360°,
        // even with an extreme steep outgoing handle `(0, 1)`.
        var doc = SceneDocument()
        doc.applyQuickLoop(.turntable360, baseScene: SceneModel())
        let animated = CurveParameter.animated(in: doc.timeline)
        #expect(animated.contains { $0.id == "camera.yaw" })

        let camKey0 = doc.timeline.track(.camera).keys[0].id
        _ = doc.timeline.setHandles(ofKeyID: camKey0, in: .camera, outHandle: .some(CurveHandle(dx: 0, dy: 1)))
        let plot = doc.timeline.curvePlot(for: yawParam, over: doc.liveScene, samplesPerSegment: 16)
        #expect(plot.keys.count == 2)
        #expect(abs((plot.keys[1].value - plot.keys[0].value) - 360) < 1e-6)
        for i in 1..<plot.samples.count {
            #expect(plot.samples[i].value >= plot.samples[i - 1].value - 1e-6)
        }

        // Placement full turns unroll continuously by +360° without a cliff at the end key.
        var spin = Timeline(length: 4)
        spin.addKey(SceneModel(), at: 0, in: [.placement])
        spin.addKey(SceneModel(), at: 4, in: [.placement])
        spin.setTurns(1, ofMomentAt: 0, in: [.placement])
        let rotY = try #require(CurveParameter.parameter(id: "placement.rotation[1]"))
        let spinPlot = spin.curvePlot(for: rotY, over: SceneModel(), samplesPerSegment: 16)
        #expect(abs((spinPlot.keys[1].value - spinPlot.keys[0].value) - 360) < 1e-6)
        for i in 1..<spinPlot.samples.count {
            #expect(spinPlot.samples[i].value >= spinPlot.samples[i - 1].value - 1e-6)
        }
    }

    // MARK: AppState 2D Drag, Handles, Camera & Control Channel

    @MainActor
    @Test func appStateCurveEditingHandlesUndoAndCameraKeys() async throws {
        let (state, undo) = AppState.forTestsWithUndo()

        let scaleParam = try #require(CurveParameter.parameter(id: "fractal.scale"))
        let distanceParam = try #require(CurveParameter.parameter(id: "camera.distance"))

        // Init Keys [0,1] on Shape is one undo step.
        state.timelineView.selectedCurveParameterID = scaleParam.id
        undo.asOneEvent { state.initCurveKeys() }
        #expect(state.timeline.track(.shape).keys.count == 2)

        // 2D drag on key 1 moves time and value as one undo step.
        let shapeKeyID = state.timeline.track(.shape).keys[1].id
        undo.asOneEvent {
            state.beginEditDrag()
            state.editCurveKey(id: shapeKeyID, parameter: scaleParam, toTime: 6.0, value: 1.9, cursorFollows: false)
            state.editCurveKey(id: shapeKeyID, parameter: scaleParam, toTime: 5.0, value: 1.75, cursorFollows: false)
            state.endEditDrag(actionName: "Edit Curve Key")
        }
        #expect(state.timeline.track(.shape).keys[1].time == 5.0)
        #expect(abs(state.timeline.track(.shape).keys[1].scene.fractal.scale - 1.75) < 1e-9)

        undo.undo()
        #expect(state.timeline.track(.shape).keys[1].time == state.timeline.length)
        #expect(abs(state.timeline.track(.shape).keys[1].scene.fractal.scale - SceneModel().fractal.scale) < 1e-9)

        undo.redo()
        #expect(state.timeline.track(.shape).keys[1].time == 5.0)
        #expect(abs(state.timeline.track(.shape).keys[1].scene.fractal.scale - 1.75) < 1e-9)

        // Direct handle drag, Smooth Tangents, and Reset Handles all undo cleanly.
        let shapeKey0ID = state.timeline.track(.shape).keys[0].id
        undo.asOneEvent {
            state.beginEditDrag()
            state.setCurveHandle(ofKeyID: shapeKey0ID, in: .shape, outHandle: .some(CurveHandle(dx: 0.25, dy: 0.7)))
            state.endEditDrag(actionName: "Edit Curve Handle")
        }
        #expect(state.timeline.track(.shape).keys[0].outHandle == CurveHandle(dx: 0.25, dy: 0.7))
        undo.asOneEvent { state.resetCurveHandles(ofKey: shapeKey0ID, in: .track(.shape)) }
        #expect(state.timeline.track(.shape).keys[0].outHandle == nil)
        undo.undo()
        #expect(state.timeline.track(.shape).keys[0].outHandle == CurveHandle(dx: 0.25, dy: 0.7))
        undo.undo()
        #expect(state.timeline.track(.shape).keys[0].outHandle == nil)

        undo.asOneEvent { state.smoothTangents(for: scaleParam) }
        #expect(state.timeline.track(.shape).keys[0].outHandle != nil)
        undo.undo()
        #expect(state.timeline.track(.shape).keys[0].outHandle == nil)

        // Vertical drag on a Camera parameter persists on the Camera key despite camera-undo rules,
        // and a vertical-only Camera drag does NOT push a phantom no-op undo step.
        state.timelineView.selectedCurveParameterID = distanceParam.id
        undo.asOneEvent { state.initCurveKeys(for: distanceParam) }
        let camKeyID = state.timeline.track(.camera).keys[1].id
        undo.removeAllActions()
        state.beginEditDrag()
        state.editCurveKey(id: camKeyID, parameter: distanceParam, toTime: nil, value: 3.1, cursorFollows: false)
        state.endEditDrag(actionName: "Edit Curve Key")
        #expect(abs(state.timeline.track(.camera).keys[1].scene.camera.distance - 3.1) < 1e-9)
        #expect(undo.canUndo == false)

        // Combined horizontal + vertical Camera drag persists value and keeps retime undoable.
        undo.asOneEvent {
            state.beginEditDrag()
            state.editCurveKey(id: camKeyID, parameter: distanceParam, toTime: 7.5, value: 2.2, cursorFollows: false)
            state.endEditDrag(actionName: "Edit Curve Key")
        }
        #expect(state.timeline.track(.camera).keys[1].time == 7.5)
        #expect(abs(state.timeline.track(.camera).keys[1].scene.camera.distance - 2.2) < 1e-9)

        // Double-click insert adds a key on the plotted track and selects it.
        undo.asOneEvent { state.addCurveKey(at: 2.5, value: 2.4, parameter: scaleParam) }
        #expect(state.timeline.track(.shape).keys.count == 3)
        #expect(state.selectedRow == .track(.shape))

        // Control channel curve commands (`curves`, `init-keys`, `smooth-tangents`) work end-to-end.
        let onReply = await state.respondToControl("curves on post.exposure")
        #expect(onReply == "ok curves on param=post.exposure")
        #expect(state.timelineView.showsCurveEditor)
        let initReply = await state.respondToControl("init-keys")
        #expect(initReply == "ok init-keys post (keys=2)")
        let smoothReply = await state.respondToControl("smooth-tangents")
        #expect(smoothReply == "ok smooth-tangents post.exposure")
        let offReply = await state.respondToControl("curves off")
        #expect(offReply == "ok curves off param=post.exposure")
        #expect(state.timelineView.showsCurveEditor == false)
    }

    /// The Animated list goes by what playback shows, as the plotted curve does: a sun that
    /// fades by its switch is animated though its stored brightness never changes, and a light
    /// one key alone has animates its brightness (it fades in), not its flat direction.
    @Test func theAnimatedListGoesByWhatPlaybackShows() {
        var on = SceneModel(), off = SceneModel()
        off.lighting.sunIsOn = false
        var bulb = Light()
        bulb.brightness = 2
        bulb.azimuth = 90
        off.lighting.lights = [bulb]
        var timeline = Timeline(length: 4)
        on.lighting.sunBrightness = off.lighting.sunBrightness
        timeline.addKey(on, at: 0, in: [.lights])
        timeline.addKey(off, at: 4, in: [.lights])
        let animated = Set(CurveParameter.animated(in: timeline).map(\.id))
        #expect(animated.contains("sunBrightness"))
        #expect(animated.contains("lights[0].brightness"))
        #expect(!animated.contains("lights[0].azimuth"))
    }

    /// On a clip with many keys the Curve Editor asks for no more samples than its graph can
    /// show: a segment shorter than the spacing is its two keys alone, one a few spacings long
    /// is cut into that many steps, a long one keeps the usual 36, and the samples that are
    /// left are the ones the full plot has there.
    @Test func closeKeysAreSampledAboutOnceASpacing() throws {
        let scale = try #require(CurveParameter.parameter(id: "fractal.scale"))
        var timeline = Timeline(length: 10)
        for (time, value) in [(0.0, 2.0), (0.05, 2.2), (0.3, 2.1), (10, 2.6)] {
            var scene = SceneModel()
            scene.fractal.scale = value
            timeline.addKey(scene, at: time, in: [.shape])
        }
        let full = timeline.curvePlot(for: scale, over: SceneModel())
        let thinned = timeline.curvePlot(for: scale, over: SceneModel(), sampleSpacing: 0.1)
        #expect(thinned.keys == full.keys)
        // 0 to 0.05 s: the end key only. 0.05 to 0.3 s: three steps. 0.3 to 10 s: all 36.
        #expect(full.samples.count == 1 + 3 * 36)
        #expect(thinned.samples.count == 1 + 1 + 3 + 36)
        let times: [Double] = thinned.samples.prefix(5).map(\.time)
        let expected: [Double] = [0, 0.05, 0.05 + 0.25 / 3, 0.05 + 0.5 / 3, 0.3]
        let apart: Double = zip(times, expected).map { abs($0 - $1) }.max() ?? 1
        #expect(apart < 1e-9)
        let lastOfThinned: [Timeline.CurveSample] = Array(thinned.samples.suffix(36))
        let lastOfFull: [Timeline.CurveSample] = Array(full.samples.suffix(36))
        #expect(lastOfThinned == lastOfFull)
    }
}
