import Foundation
import Testing
import simd
@testable import Foldscape

/// Candidates for the Macro Softbox and Backlit Coral moods (step 90): one sheet a mood, its
/// candidates across and five scenes down (`scenes(withWax:)`). Each candidate is a whole
/// `LightingMood`, applied as the chip applies it. `survey` renders every built-in preset
/// under one candidate of each mood, to choose the scenes from. Use it again before changing
/// either mood.
/// Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_MOOD_SHEETS=1 scripts/test.sh MoodSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeMoods/macro-softbox.png` and
/// `backlit-coral.png`, and `survey.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MOOD_SHEETS"] != nil))
struct MoodSheets {
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeMoods")

    /// The scenes: ten pictures from the Lumen gallery (https://dk-notice.github.io/lumen/),
    /// chosen by the owner's wish from its collections as the kind these moods are for, and
    /// stored without their timelines in `FoldscapeTests/MoodScenes/`, as `.json`: every
    /// `.foldscape` in the test bundle is one of `GalleryTests`' pictures and needs a stored
    /// reference. For the softbox, matte
    /// specimens and close-ups of bone, porcelain and coral. For the backlight, thin fins,
    /// petals and sheets: the two from The Thin Places have Subsurface of their own, the
    /// other three are made wax with Directionality, which is what that light is for.
    static func scenes(withWax: Bool) throws -> [(name: String, scene: SceneModel)] {
        func stored(_ name: String, wax: Bool = false) throws -> (name: String, scene: SceneModel) {
            let url = try #require(Bundle(for: MoodSceneToken.self).url(forResource: name, withExtension: "json"),
                                   "no stored scene \(name)")
            var scene = try SceneFile.contents(from: Data(contentsOf: url)).scene
            if wax { Self.makeWax(&scene) }
            return (wax ? "\(name), wax" : name, scene)
        }
        if withWax {
            return [try stored("Gills", wax: true), try stored("A Second Match"), try stored("Selvedge", wax: true),
                    try stored("The Silk Merchant", wax: true), try stored("Orchard at Dawn")]
        }
        return [try stored("Fossil of a Song"), try stored("Porcelain"), try stored("Porcelain Reef"),
                try stored("A Borrowed Coat"), try stored("A Creature That Remembered the Sea")]
    }

    /// Subsurface as the backlight wants it: deep for the part's thickness, mostly straight on.
    static func makeWax(_ scene: inout SceneModel) {
        scene.material.roughness = 0.3
        scene.material.subsurface = 1
        scene.material.subsurfaceDepth = 0.4
        scene.material.subsurfaceAnisotropy = 0.75
    }

    /// A bulb on an arm fixed to the camera: its distances are camera distances.
    static func travelling(azimuth: Double, elevation: Double, distance: Double, radius: Double,
                           brightness: Double, colour: SIMD3<Double>, fullAt: Double = 1,
                           falloff: Double = 1) -> Light {
        Light(kind: .local, azimuth: azimuth, elevation: elevation, brightness: brightness,
              colour: colour, followsCamera: true, falloff: falloff, localDistance: distance,
              localRadius: radius, travelsWithCamera: true, referenceDistance: fullAt)
    }

    static func mood(_ name: String, sun: Light, lights: [Light], sky: Double = 0,
                     horizon: SIMD3<Double> = [0, 0, 0], zenith: SIMD3<Double> = [0, 0, 0]) -> LightingMood {
        LightingMood(name: name, help: "", sun: sun, extraLights: lights, skyBrightness: sky,
                     skyHorizon: horizon, skyZenith: zenith, haloStrength: 0,
                     haloSize: Lighting.referenceHaloSize)
    }

    // MARK: Macro Softbox

    /// The faint cool rim, as the sun: from behind and to the left, turning with the camera.
    static func coolRim(_ brightness: Double) -> Light {
        Light(kind: .directional, azimuth: -140, elevation: 25, size: 16, brightness: brightness,
              colour: [0.74, 0.85, 1.0], followsCamera: true)
    }

    static let softWhite = SIMD3<Double>(1.0, 0.97, 0.93)

    /// E became `LightingMood.macroSoftbox` (owner, 2027-01-01).
    static func softboxCandidates() -> [LightingMood] {
        func key(_ azimuth: Double, _ elevation: Double, _ distance: Double, _ radius: Double,
                 _ brightness: Double, falloff: Double = 1) -> Light {
            travelling(azimuth: azimuth, elevation: elevation, distance: distance, radius: radius,
                       brightness: brightness, colour: softWhite, falloff: falloff)
        }
        return [
            mood("A: key 55/35, out 1.0, r 0.35", sun: coolRim(0.5), lights: [key(55, 35, 1.0, 0.35, 3)]),
            mood("B: closer, bigger: out 0.75, r 0.6", sun: coolRim(0.5), lights: [key(55, 35, 0.75, 0.6, 3)]),
            mood("C: from the side: 80/20", sun: coolRim(0.5), lights: [key(80, 20, 1.0, 0.35, 3)]),
            mood("D: from above: 30/62", sun: coolRim(0.5), lights: [key(30, 62, 1.0, 0.35, 3)]),
            mood("E: A, fall-off 0.5", sun: coolRim(0.5), lights: [key(55, 35, 1.0, 0.35, 3, falloff: 0.5)]),
            mood("F: A, rim three times as bright", sun: coolRim(1.5), lights: [key(55, 35, 1.0, 0.35, 3)]),
        ]
    }

    // MARK: Backlit Coral

    static let molten = SIMD3<Double>(1.0, 0.42, 0.12)
    static let warmKey = SIMD3<Double>(1.0, 0.84, 0.66)

    /// The warm grazing key, as the sun: from the side, low, turning with the camera.
    static func grazingKey(_ brightness: Double, azimuth: Double = 100) -> Light {
        Light(kind: .directional, azimuth: azimuth, elevation: 14, size: 8, brightness: brightness,
              colour: warmKey, followsCamera: true)
    }

    /// A dim ember sky, so the shadows the two lights leave are not pure black.
    static let emberHorizon = SIMD3<Double>(0.10, 0.045, 0.02)
    static let emberZenith = SIMD3<Double>(0.03, 0.015, 0.012)

    /// The backlight stands behind the shape on the side away from the key, so its rim
    /// falls along the edges the key leaves dark. C became `LightingMood.backlitCoral`
    /// (owner, 2027-01-01).
    static func backlitCandidates() -> [LightingMood] {
        func back(_ azimuth: Double, _ elevation: Double, _ brightness: Double) -> Light {
            travelling(azimuth: azimuth, elevation: elevation, distance: 1.0, radius: 0.3,
                       brightness: brightness, colour: molten)
        }
        return [
            mood("A: back -155/25 at 8, key 1.2", sun: grazingKey(1.2), lights: [back(-155, 25, 8)]),
            mood("B: behind and above: 180/35", sun: grazingKey(1.2), lights: [back(180, 35, 8)]),
            mood("C: more to the side: -130/20", sun: grazingKey(1.2), lights: [back(-130, 20, 8)]),
            mood("D: A, backlight at 16", sun: grazingKey(1.2), lights: [back(-155, 25, 16)]),
            mood("E: A, key at 2.4", sun: grazingKey(2.4), lights: [back(-155, 25, 8)]),
            mood("F: A, a dim ember sky", sun: grazingKey(1.2), lights: [back(-155, 25, 8)],
                 sky: 0.25, horizon: emberHorizon, zenith: emberZenith),
        ]
    }

    // MARK: Sheets

    @Test func macroSoftbox() throws {
        try sheet("macro-softbox", Self.softboxCandidates(), scenes: Self.scenes(withWax: false))
    }

    @Test func backlitCoral() throws {
        try sheet("backlit-coral", Self.backlitCandidates(), scenes: Self.scenes(withWax: true))
    }

    /// Every built-in preset under one candidate of each mood, as saved and as wax: the sheet
    /// to choose the comparison scenes from.
    @Test func survey() throws {
        let presets = PresetLibrary.standard.builtInPresets()
        let softbox = Self.softboxCandidates()[2], backlit = Self.backlitCandidates()[2]
        let grid = TileGrid(columns: 8, rows: (presets.count * 4 + 7) / 8, tileWidth: 300,
                            tileHeight: 200, captionSize: 12)
        var tile = 0
        for preset in presets {
            var wax = preset.scene
            Self.makeWax(&wax)
            for (label, base, mood) in [("softbox", preset.scene, softbox), ("softbox, wax", wax, softbox),
                                        ("backlit", preset.scene, backlit), ("backlit, wax", wax, backlit)] {
                var scene = base
                scene.lighting = base.lighting.applying(mood)
                grid.render(scene.clamped(), samples: 96, caption: "\(preset.name) · \(label)",
                            column: tile % 8, row: tile / 8)
                tile += 1
            }
        }
        try grid.write("survey", into: Self.output)
    }

    private func sheet(_ name: String, _ candidates: [LightingMood],
                       scenes: [(name: String, scene: SceneModel)]) throws {
        let grid = TileGrid(columns: candidates.count, rows: scenes.count, tileWidth: 360,
                            tileHeight: 240, captionSize: 13)
        for (row, (sceneName, base)) in scenes.enumerated() {
            for (column, candidate) in candidates.enumerated() {
                var scene = base
                scene.lighting = base.lighting.applying(candidate)
                grid.render(scene.clamped(), samples: 256,
                            caption: row == 0 ? candidate.name : "\(sceneName) · \(candidate.name.prefix(1))",
                            column: column, row: row)
            }
        }
        try grid.write(name, into: Self.output)
        print("MOOD SHEET: \(Self.output.path)/\(name).png")
    }
}

private final class MoodSceneToken {}
