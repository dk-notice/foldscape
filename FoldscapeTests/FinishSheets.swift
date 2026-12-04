import Foundation
import Testing
@testable import Foldscape

/// A material per color (step 33b): `trial.png`, the looks it gives on the default shape (Gradient),
/// Cathedral, Fractal Football and Megastructure (Planes); `plane-coverage.png`, which plane colors
/// show on each preset at Fold detail 0, 0.5 and 1 (a per-plane material only shows where its
/// plane does). Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_FINISH_SHEETS=1 scripts/test.sh FinishSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeFinishes/<sheet>.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["FINISH_SHEETS"] != nil))
struct FinishSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeFinishes")
    static let tileWidth = 360, tileHeight = 240

    typealias Look = (label: String, change: (inout SceneModel) -> Void)

    /// One sheet: `bases` down, `looks` across.
    static func sheet(_ name: String, bases: [(String, SceneModel)], looks: [Look], samples: Int) throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let labelHeight = 20, margin = 8
        let canvas = Canvas(width: margin + looks.count * (Self.tileWidth + margin),
                            height: margin + bases.count * (Self.tileHeight + labelHeight + margin))
        for (row, base) in bases.enumerated() {
            for (column, look) in looks.enumerated() {
                var scene = base.1
                look.change(&scene)
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: samples,
                    scene: scene.clamped(), debugView: .shaded))
                let x = margin + column * (Self.tileWidth + margin)
                let top = margin + row * (Self.tileHeight + labelHeight + margin)
                canvas.text("\(base.0): \(look.label)", x: x, y: top + 2, size: 12)
                canvas.image(picture, x: x, y: top + labelHeight)
            }
        }
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "\(name).png"))
        print("FINISH SHEETS: \(Self.output.path)")
    }

    static func megastructure() throws -> SceneModel {
        try #require(PresetLibrary.standard.builtInPresets().first { $0.name == "Megastructure" }).scene
    }

    static func planes(_ scene: SceneModel) -> SceneModel {
        var scene = scene
        scene.material.gradientAmount = 0
        scene.material.foldAmount = 1
        return scene
    }

    static let gold = MaterialPreset.gold.colour!
    static let polishedMetal = Finish(roughness: 0.15, metal: 1)
    static let goldFinish = Finish(roughness: 0.2, metal: 1)
    static let polishedStone = Finish(roughness: 0.2, metal: 0)

    /// Per-color finishes on, every color matte, then `change`.
    static func perColour(_ change: @escaping (inout Material) -> Void) -> (inout SceneModel) -> Void {
        { scene in
            scene.material.finishPerColour = true
            change(&scene.material)
        }
    }

    /// The trial (step 33b): a row per kind of scene, the matte look first, then what a
    /// material per color gives there (and, for comparison, a whole-surface material of today).
    @Test func trial() throws {
        var close = SceneModel()
        close.camera.distance *= 0.45
        let presets = PresetLibrary.standard.builtInPresets()
        func preset(_ name: String) throws -> SceneModel {
            Self.planes(try #require(presets.first { $0.name == name }).scene)
        }
        // Planes shows several plane colors only on some shapes (`planeCoverage`): on the
        // default shape plane 0 covers nearly everything at any Fold detail.
        var cathedral = try preset("Cathedral")
        cathedral.material.foldDetail = 0.5  // a main color (plane 3) with a tracery of plane 2
        var football = try preset("Fractal Football")
        football.material.foldDetail = 0     // big wedges of planes 0, 1 and 2
        var megastructure = try preset("Megastructure")  // planes 0 orange, 1 near-black, 2 red
        megastructure.camera.distance *= 0.75
        // Deep Pastels, the default gradient: 0 deep purple, 1 mauve, 2 green (the rims),
        // 3 periwinkle, 4 lilac (the faces).
        let rows: [(name: String, base: SceneModel, looks: [Look])] = [
            ("Default close", close, [
                ("matte (today)", { _ in }),
                ("green rims turned gold metal", Self.perColour { m in
                    m.gradientColours[2] = Self.gold; m.gradientFinishes[2] = Self.goldFinish }),
                ("whole surface Polished Metal (today)", { $0.material = $0.material.applying(.polishedMetal) }),
                ("faces polished stone, rest matte", Self.perColour { m in
                    m.gradientFinishes[3] = Self.polishedStone; m.gradientFinishes[4] = Self.polishedStone }),
                ("bands 2, 4 polished metal, rest matte", Self.perColour { m in
                    for i in [1, 3] { m.gradientFinishes[i] = Self.polishedMetal } }),
            ]),
            ("Default", SceneModel(), [
                ("whole surface Gold (today)", { $0.material = $0.material.applying(.gold) }),
                ("Gold with matte snow on top", { scene in
                    scene.material = scene.material.applying(.gold)
                    scene.material.slopeAmount = 0.8
                    scene.material.finishPerColour = true
                    scene.material.planeFinishes = Array(repeating: Self.goldFinish, count: Material.planeColourCount)
                }),
                ("green rims turned gold metal", Self.perColour { m in
                    m.gradientColours[2] = Self.gold; m.gradientFinishes[2] = Self.goldFinish }),
                ("rims gold, faces polished stone", Self.perColour { m in
                    m.gradientColours[2] = Self.gold; m.gradientFinishes[2] = Self.goldFinish
                    m.gradientFinishes[3] = Self.polishedStone; m.gradientFinishes[4] = Self.polishedStone }),
            ]),
            ("Cathedral, Planes", cathedral, [
                ("matte (today)", { _ in }),
                ("tracery gold", Self.perColour { m in m.planeColours[2] = Self.gold; m.planeFinishes[2] = Self.goldFinish }),
                ("tracery gold, stone polished", Self.perColour { m in
                    m.planeColours[2] = Self.gold; m.planeFinishes[2] = Self.goldFinish; m.planeFinishes[3] = Self.polishedStone }),
                ("tracery gold, under Lacquer coat", Self.perColour { m in
                    m.planeColours[2] = Self.gold; m.planeFinishes[2] = Self.goldFinish; m.coat = 1 }),
            ]),
            ("Football, Planes", football, [
                ("matte (today)", { _ in }),
                ("one wedge color gold", Self.perColour { m in m.planeColours[0] = Self.gold; m.planeFinishes[0] = Self.goldFinish }),
                ("one wedge color polished metal", Self.perColour { m in m.planeFinishes[2] = Self.polishedMetal }),
                ("each wedge color its own finish", Self.perColour { m in
                    m.planeFinishes[0] = Self.goldFinish; m.planeColours[0] = Self.gold
                    m.planeFinishes[1] = Self.polishedStone }),
            ]),
            ("Megastructure, Planes", megastructure, [
                ("matte (today)", { _ in }),
                ("red parts polished metal", Self.perColour { m in m.planeFinishes[2] = Self.polishedMetal }),
                ("dark parts polished steel", Self.perColour { m in m.planeFinishes[1] = Self.polishedMetal }),
                ("red parts gold", Self.perColour { m in m.planeColours[2] = Self.gold; m.planeFinishes[2] = Self.goldFinish }),
            ]),
        ]
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let labelHeight = 20, margin = 8, columns = rows.map(\.looks.count).max() ?? 0
        let canvas = Canvas(width: margin + columns * (Self.tileWidth + margin),
                            height: margin + rows.count * (Self.tileHeight + labelHeight + margin))
        for (row, entry) in rows.enumerated() {
            for (column, look) in entry.looks.enumerated() {
                var scene = entry.base
                look.change(&scene)
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: 512,
                    scene: scene.clamped(), debugView: .shaded))
                let x = margin + column * (Self.tileWidth + margin)
                let top = margin + row * (Self.tileHeight + labelHeight + margin)
                canvas.text("\(entry.name): \(look.label)", x: x, y: top + 2, size: 12)
                canvas.image(picture, x: x, y: top + labelHeight)
            }
        }
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "trial.png"))
        print("FINISH SHEETS: \(Self.output.path)")
    }

    /// Which plane colors show, preset by preset: every plane a vivid color of its own (red,
    /// green, blue, yellow, magenta, cyan, white for planes 0–6), matte, Planes at Fold color 1.
    @Test func planeCoverage() throws {
        let vivid: [SIMD3<Double>] = [[0.8, 0.05, 0.05], [0.05, 0.6, 0.05], [0.05, 0.1, 0.8], [0.8, 0.7, 0.05],
                                      [0.7, 0.05, 0.7], [0.05, 0.7, 0.7], [0.8, 0.8, 0.8]]
        var bases: [(String, SceneModel)] = [("Default", SceneModel())]
        for preset in PresetLibrary.standard.builtInPresets() { bases.append((preset.name, preset.scene)) }
        let looks: [Look] = [0.0, 0.5, 1.0].map { detail in
            ("Fold detail \(detail)", { scene in
                scene = Self.planes(scene)
                scene.material.planeColours = vivid
                scene.material.foldDetail = detail
                scene.material.slopeAmount = 0
            })
        }
        try Self.sheet("plane-coverage", bases: bases, looks: looks, samples: 32)
    }
}
