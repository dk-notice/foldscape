import Foundation
import Metal
import Testing
@testable import Foldscape

/// Every setting must reach the GPU (step 40c-1). `EverySettingTests` guards the model (save,
/// blend, clamp, undo), but a setting the uniforms' initializers forget (`Renderer/*Uniforms+*.swift`)
/// compiles, saves, blends and undoes, and its slider silently does nothing.
///
/// Like `EverySettingTests`, this reads the settings from the scene's saved form, so a new setting
/// is checked the day it is added. Each one is changed alone, from `EverySettingTests.changed` to
/// another value, and what the renderer sends for a frame must change: the uniforms' fields, or
/// the compiled kernel (`PipelineKey`). Some settings only count for one kind of light (a
/// headlight sits at the camera, so its Azimuth does nothing), so the check runs twice, with the
/// two extra lights' kinds swapped: a setting must reach the GPU in one of the two. A setting that
/// rightly never does goes in `staysOnTheCPU`, with its reason.
@Suite(.tags(.model))
@MainActor
struct SettingReachesGPUTests {
    /// Settings that change nothing the GPU is sent, and why. None today.
    static let staysOnTheCPU: [String: String] = [:]

    /// `scene` with its extra lights' kinds swapped (headlight ↔ directional), their other values kept.
    static func lightKindsSwapped(_ scene: SceneModel) -> SceneModel {
        var scene = scene
        for index in scene.lighting.lights.indices {
            scene.lighting.lights[index].kind = scene.lighting.lights[index].kind == .headlight ? .directional : .headlight
        }
        return scene
    }

    /// Where each setting's new value comes from, for a scene with `changed`'s light kinds:
    /// `other`, with what `other` shares with `changed` made different (the switches, the
    /// lights' kinds) and a shape morph, which `other` doesn't have (a morph only exists during a blend).
    static let source: SceneModel = {
        var scene = lightKindsSwapped(EverySettingTests.other)
        scene.ground.isShown = false
        scene.lighting.fog.isShown = false
        scene.lighting.separateBackground = false
        scene.post.glow.isShown = false
        scene.fractal.shapeMorph = ShapeMorph(
            shape: BaseShape(kind: .cylinder, size: 0.6, thickness: 0.4, rounding: 0.2, cutRadius: 0.3, cutAxis: .x),
            amount: 0.7)
        scene.fractal.cutout.kind = .sphere
        scene.fractal.slice4D.isEnabled = false
        scene.fractal.schedule.isEnabled = false
        scene.fractal.warp.inversionEnabled = false
        scene.fractal.warp.repeatMode = .tile
        scene.material.gradientSource = .cavity
        scene.material.gradientSourceMorph = Material.GradientSourceMorph(source: .orbit, amount: 0.4)
        scene.material.cutFace.isEnabled = false
        return scene
    }()

    /// The two runs: a scene, and where its settings' new values come from (lights of the opposite kinds).
    static let runs = [(EverySettingTests.changed, source), (lightKindsSwapped(EverySettingTests.changed), lightKindsSwapped(source))]

    /// What one frame of `scene` sends to the GPU, as `Renderer.encodeSample` and
    /// `encodePresent` build it: every uniform's fields and the kernel's key. A copy of their
    /// lines: a uniform added there must be added here too (a comment there says so).
    static func sent(for scene: SceneModel) -> (fields: [String: String], kernel: PipelineKey) {
        let aspect = 1.5
        let present = PresentUniforms(sampleCount: 1, debugView: .shaded, denoisedWeight: 0, denoisedSampleCount: 1,
                                      post: scene.post, headroom: 1, output: .picture, height: 100)
        return ([
            "camera": fields(CameraUniforms(scene.camera, lens: scene.lens, aspect: aspect)),
            "fractal": fields(FractalUniforms(scene.fractal, placement: scene.placement)),
            "lighting": fields(LightingUniforms(scene)),
            "material": fields(MaterialUniforms(scene)),
            "present": fields(present),
            "glowSize": fields(Float(scene.post.glow.sampledSize)),
            // Adaptive exports only: how much light the glow can add (`Renderer.encodeSample`,
            // `FinalRender`'s convergence pass).
            "adaptiveGlowScale": fields(Float(scene.post.glow.peakLight) / max(Float(scene.post.exposureScale), 1e-4)),
            "glowLightScale": fields(Float(scene.post.glow.peakLight)),
        ], PipelineKey(for: scene.fractal))
    }

    /// A uniform's fields as text, every one with its exact value (Swift prints the shortest
    /// digits that read back as the same float). Fields, not raw bytes: the padding between them
    /// holds whatever was in memory. Enums from `SharedTypes.h` print only their type's name, so
    /// they are written as their raw value.
    static func fields(_ value: Any) -> String {
        func raw<T: RawRepresentable>(_ value: T) -> String { "\(value.rawValue)" }
        if let value = value as? any RawRepresentable { return raw(value) }
        if value is any SIMD { return String(reflecting: value) }
        let children = Mirror(reflecting: value).children
        if children.isEmpty { return String(reflecting: value) }
        return "(" + children.map { "\($0.label ?? ""): \(fields($0.value))" }.joined(separator: ", ") + ")"
    }

    /// `value` with the setting at `path` (as `EverySettingTests.settings(of:)` names it) taken
    /// from `source`. Where `source`'s list is shorter (`changed` has more fold planes than
    /// `other`), the value comes from the first entry of each list instead; where `value` has no
    /// such part (an optional one, such as a shape morph), it gets `source`'s whole part.
    /// Nil when `source` has no such setting, or `value`'s list is too short to hold it.
    static func replacingSetting<T: Codable>(at path: String, in value: T, from source: T) throws -> T? {
        func json(_ value: T) throws -> Any {
            try JSONSerialization.jsonObject(with: JSONEncoder().encode(value), options: .mutableContainers)
        }
        let target = try json(value), from = try json(source)
        let keys = path.split(separator: ".").map(String.init)
        func child(_ node: Any, _ key: String) -> Any? {
            if let list = node as? NSArray, let index = Int(key) { return index < list.count ? list[index] : nil }
            return (node as? NSDictionary)?[key]
        }
        func sourceValue(at keys: some Collection<String>) -> Any? {
            keys.reduce(Optional(from)) { node, key in node.flatMap { child($0, key) } }
                ?? keys.map { Int($0) == nil ? $0 : "0" }.reduce(Optional(from)) { node, key in node.flatMap { child($0, key) } }
        }
        guard sourceValue(at: keys) != nil else { return nil }
        // Down to the last part `value` has; what's below it comes whole from `source`.
        var node: Any = target, depth = 0
        while depth < keys.count - 1, let next = child(node, keys[depth]) { node = next; depth += 1 }
        let key = keys[depth]
        let newValue = try #require(sourceValue(at: keys.prefix(depth + 1)))
        if let list = node as? NSMutableArray, let index = Int(key) {
            guard index < list.count else { return nil }  // `value`'s list is shorter: no such setting to change
            list[index] = newValue
        } else {
            try #require(node as? NSMutableDictionary)[key] = newValue
        }
        return try JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: target))
    }

    @Test func buildingTheSameSceneTwiceSendsTheSameFields() throws {
        let one = Self.sent(for: EverySettingTests.changed), two = Self.sent(for: EverySettingTests.changed)
        #expect(one.fields == two.fields && one.kernel == two.kernel)
    }

    /// The settings whose change, in `scene`, sends the GPU nothing new; nil for a setting with no
    /// new value to try (missing from `source`, or the same there).
    static func silentSettings(in scene: SceneModel, from source: SceneModel) throws -> [String: Bool?] {
        let before = sent(for: scene), settings = try EverySettingTests.settings(of: scene)
        var silent: [String: Bool?] = [:]
        for path in settings.keys where staysOnTheCPU[path] == nil {
            guard let edited = try replacingSetting(at: path, in: scene, from: source),
                  try EverySettingTests.settings(of: edited) != settings
            else { silent[path] = .some(nil); continue }
            let after = sent(for: edited)
            silent[path] = after.fields == before.fields && after.kernel == before.kernel
        }
        return silent
    }

    @Test func everySettingChangesWhatTheGPUIsSent() throws {
        let results = try Self.runs.map { try Self.silentSettings(in: $0.0, from: $0.1) }
        let paths = results.flatMap(\.keys)
        let untried = Set(paths.filter { path in results.contains { $0[path] == .some(nil) } }).sorted()
        let silent = Set(paths.filter { path in results.allSatisfy { $0[path] == true } }).sorted()
        #expect(untried.isEmpty, "Give these settings a different value in `source`: \(untried)")
        #expect(silent.isEmpty, """
            These settings change nothing the GPU is sent: add them to the uniforms \
            (Renderer/*Uniforms+*.swift), or to `staysOnTheCPU` with the reason: \(silent)
            """)
    }
}
