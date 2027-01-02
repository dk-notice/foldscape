import Foundation
import Metal
import Testing
@testable import Foldscape

/// Step 24a's option sheet: kinds of ground, colours and heights under two scenes, with a high
/// and a low sun, for the owner to choose from (step 24a). Kept to compare grounds again.
/// And the ground's shine (step 30b): one sheet per scene, the ground's Roughness across, its
/// Metal and colour down. And its ripples (step 30c): the three patterns down, steepness or
/// size across, on a mirror and on dark water. And the recipes across, in daylight and on black,
/// and a disc's Edge fade across with each recipe down (step 86).
/// Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_GROUND_SHEETS=1 scripts/test.sh GroundSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeGround/ground-options.png` and
/// `ground-shine-default.png`, `ground-shine-megastructure.png`, `ripple-steepness-….png`,
/// `ripple-size-….png`, `ground-recipes.png`, `ground-edge-fade.png`. Choices: `docs/features/ground.md`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["GROUND_SHEETS"] != nil))
struct GroundSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeGround")
    static let tileWidth = 360, tileHeight = 240, samples = 256

    /// Ground colours as reflectance in linear light (what the shader takes).
    nonisolated static let grey = simd_float3(repeating: 0.25)
    static let warm = simd_float3(0.40, 0.25, 0.15)
    static let dark = simd_float3(repeating: 0.04)

    /// Where a shape is lowest (world y) and how far it reaches sideways from its middle,
    /// measured as the surface probe does: a narrow camera far below looks straight up and
    /// each pixel reports how far its ray went before meeting the surface.
    static func footprint(of scene: SceneModel) -> (lowest: Double, reach: Double) {
        let size = 160
        let camera = OrbitCamera(target: scene.placement.position, distance: 60, yaw: 0, pitch: -89, fieldOfView: 12)
        var shaped = scene
        shaped.camera = camera
        shaped.lens.aperture = 0
        let probe = renderer.renderAccumulation(width: size, height: size, samples: 1, scene: shaped, debugView: .focusProbe)
        let values = probe.rgbaFloats()
        var lowest = Double.infinity, reach = 0.0
        for row in 0..<size {
            for column in 0..<size {
                let t = Double(values[4 * (row * size + column)])
                guard t > 0 else { continue }
                let direction = camera.rayDirection(throughImageX: (Double(column) + 0.5) / Double(size),
                                                    y: (Double(row) + 0.5) / Double(size), aspect: 1)
                let point = camera.position + t * direction
                lowest = min(lowest, point.y)
                let sideways = SIMD2(point.x - scene.placement.position.x, point.z - scene.placement.position.z)
                reach = max(reach, simd_length(sideways))
            }
        }
        precondition(lowest.isFinite, "the probe found no surface")
        return (lowest, reach)
    }

    /// The shine and ripple sheets' layout: bigger captions and margins than the other sheets.
    static func grid(columns: Int, rows: Int) -> TileGrid {
        TileGrid(columns: columns, rows: rows, tileWidth: tileWidth, tileHeight: tileHeight,
                 captionHeight: 24, margin: 10, captionSize: 15)
    }

    struct Option {
        var name: String
        var mode: GroundMode
        var colour = GroundSheets.grey
        var sunk = false   // a little into the shape instead of touching it
        var disc = false
    }

    static let options: [Option] = [
        Option(name: "No ground", mode: .off),
        Option(name: "Matte grey", mode: .matte),
        Option(name: "Matte warm", mode: .matte, colour: warm),
        Option(name: "Matte dark", mode: .matte, colour: dark),
        Option(name: "Grey disc", mode: .matte, disc: true),
        Option(name: "Grey, sunk in", mode: .matte, sunk: true),
    ]

    static func scenes() throws -> [(name: String, scene: SceneModel)] {
        // Pulled back and tilted down a little so the ground shows round the shape.
        func viewed(_ scene: SceneModel) -> SceneModel {
            var scene = scene
            scene.camera.distance *= 1.5
            scene.camera.pitch = max(scene.camera.pitch, 22)
            scene.camera.target = scene.placement.position
            return scene
        }
        return [("Default", viewed(SceneModel())), ("Megastructure", viewed(try SceneModel.megastructureFixture()))]
    }

    @Test func optionSheet() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let labelHeight = 28, margin = 12
        // Each scene with a high and a low sun, then the default seen from low down (pitch 5°),
        // where an endless ground meets the sky at the horizon.
        var low = try Self.scenes()[0]
        low.name = "Default seen from low down"
        low.scene.camera.pitch = 5
        let rows = try Self.scenes().flatMap { scene in [(scene, 50.0, "high sun"), (scene, 15.0, "low sun")] }
            + [(low, 30.0, "sun")]
        let canvas = Canvas(width: margin + Self.options.count * (Self.tileWidth + margin),
                            height: labelHeight + rows.count * (Self.tileHeight + labelHeight + margin))
        for (column, option) in Self.options.enumerated() {
            canvas.text(option.name, x: margin + column * (Self.tileWidth + margin), y: 6, size: 18)
        }
        for (rowIndex, ((name, base), elevation, sunName)) in rows.enumerated() {
            let (lowest, reach) = Self.footprint(of: base)
            var scene = base
            scene.lighting.sunElevation = elevation
            let top = labelHeight + rowIndex * (Self.tileHeight + labelHeight + margin)
            canvas.text("\(name), \(sunName) (\(Int(elevation))°)", x: margin, y: top + 4, size: 16)
            for (column, option) in Self.options.enumerated() {
                let height = option.sunk ? lowest + 0.12 * reach : lowest
                var tile = scene
                tile.ground = Ground(isShown: option.mode == .matte, height: height, colour: SIMD3(option.colour),
                                     shape: option.disc ? .disc : .endless, radius: 1.25 * reach)
                let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                    width: Self.tileWidth, height: Self.tileHeight, samples: Self.samples,
                    scene: tile, debugView: .shaded))
                canvas.image(picture, x: margin + column * (Self.tileWidth + margin), y: top + labelHeight)
            }
        }
        try canvas.pixelImage().writePNG(to: Self.output.appending(path: "ground-options.png"))
        print("GROUND SHEET: \(Self.output.path)")
    }

    /// The ground's shine (step 30b): Roughness across, Metal and the ground's colour down, the
    /// camera a little lower than on the option sheet so the reflection shows.
    @Test func shineSheets() throws {
        let roughnesses = [1.0, 0.6, 0.4, 0.2, 0.1, 0.0]
        let rows: [(name: String, metal: Double, colour: simd_float3)] = [
            ("Metal 0, grey", 0, Self.grey), ("Metal 0, dark", 0, Self.dark),
            ("Metal 1, grey", 1, Self.grey), ("Metal 1, near white", 1, simd_float3(repeating: 0.9)),
        ]
        for (name, base) in try Self.scenes() {
            var scene = base
            scene.camera.pitch = 14
            let (lowest, _) = Self.footprint(of: scene)
            let grid = Self.grid(columns: roughnesses.count, rows: rows.count)
            for (rowIndex, row) in rows.enumerated() {
                for (column, roughness) in roughnesses.enumerated() {
                    var tile = scene
                    tile.ground = Ground(isShown: true, height: lowest, colour: SIMD3(row.colour),
                                         roughness: roughness, metal: row.metal)
                    grid.render(tile, samples: Self.samples, caption: "\(row.name), Roughness \(roughness)",
                                column: column, row: rowIndex)
                }
            }
            try grid.write("ground-shine-\(name.lowercased())", into: Self.output)
        }
        print("GROUND SHEET: \(Self.output.path)")
    }

    /// Ripples (step 30c): the patterns down, how steep across (`ripple-steepness-…`) and how
    /// long across (`ripple-size-…`), on a mirror and on dark water, from a low camera.
    @Test func rippleSheets() throws {
        let grounds: [(name: String, ground: Ground)] = [
            ("mirror", Ground(isShown: true, colour: [0.8, 0.8, 0.8], roughness: 0.05, metal: 1)),
            ("water", Ground(isShown: true, colour: [0.01, 0.03, 0.04], roughness: 0.05, metal: 0)),
        ]
        let steepnesses = [0.0, 0.03, 0.06, 0.12, 0.25], sizes = [0.05, 0.15, 0.4, 1.0, 2.5]
        for (sceneName, base) in try Self.scenes() {
            var scene = base
            scene.camera.pitch = 10
            let (lowest, _) = Self.footprint(of: scene)
            for (groundName, ground) in grounds {
                for (sheet, values) in [("steepness", steepnesses), ("size", sizes)] {
                    let grid = Self.grid(columns: values.count, rows: Ground.RipplePattern.allCases.count)
                    for (rowIndex, pattern) in Ground.RipplePattern.allCases.enumerated() {
                        for (column, value) in values.enumerated() {
                            var tile = scene
                            tile.ground = ground
                            tile.ground.height = lowest
                            tile.ground.ripplePattern = pattern
                            tile.ground.ripples = sheet == "steepness" ? value : 0.1
                            tile.ground.rippleSize = sheet == "size" ? value : 0.3
                            grid.render(tile, samples: Self.samples,
                                        caption: "\(pattern.rawValue), ripples \(tile.ground.ripples), size \(tile.ground.rippleSize)",
                                        column: column, row: rowIndex)
                        }
                    }
                    try grid.write("ripple-\(sheet)-\(sceneName.lowercased())-\(groundName)", into: Self.output)
                }
            }
        }
        print("GROUND SHEET: \(Self.output.path)")
    }

    /// The view for the recipe and edge sheets: a studio shot on black (the Pure Black mood),
    /// where a ground's edge and its reflections show most.
    static func studio(_ scene: SceneModel, pitch: Double) -> SceneModel {
        var scene = scene
        scene.camera.pitch = pitch
        scene.lighting = scene.lighting.applying(.pureBlack)
        return scene
    }

    /// The recipes (step 86) across, from above and from low down, in daylight and on black.
    @Test func recipeSheet() throws {
        let base = try Self.scenes()[0].scene
        let (lowest, _) = Self.footprint(of: base)
        var daylight = base
        daylight.camera.pitch = 8
        let rows: [(name: String, scene: SceneModel)] = [
            ("from above", base), ("from low down", daylight),
            ("on black, from above", Self.studio(base, pitch: 22)), ("on black, from low down", Self.studio(base, pitch: 8)),
        ]
        let grid = Self.grid(columns: GroundRecipe.all.count, rows: rows.count)
        for (rowIndex, row) in rows.enumerated() {
            for (column, recipe) in GroundRecipe.all.enumerated() {
                var tile = row.scene
                tile.ground = Ground(isShown: true, height: lowest).made(of: recipe)
                grid.render(tile, samples: Self.samples, caption: "\(recipe.name), \(row.name)", column: column, row: rowIndex)
            }
        }
        try grid.write("ground-recipes", into: Self.output)
        print("GROUND SHEET: \(Self.output.path)")
    }

    /// A disc's Edge fade (step 86) across, each recipe down, on black: the disc reaches twice
    /// as far as the shape.
    @Test func edgeFadeSheet() throws {
        let fades = [0.0, 0.15, 0.3, 0.5, 0.75, 1.0]
        let base = Self.studio(try Self.scenes()[0].scene, pitch: 22)
        let (lowest, reach) = Self.footprint(of: base)
        let grid = Self.grid(columns: fades.count, rows: GroundRecipe.all.count)
        for (rowIndex, recipe) in GroundRecipe.all.enumerated() {
            for (column, fade) in fades.enumerated() {
                var tile = base
                tile.ground = Ground(isShown: true, height: lowest, shape: .disc, radius: 2 * reach, edgeFade: fade)
                    .made(of: recipe)
                grid.render(tile, samples: Self.samples, caption: "\(recipe.name), Edge fade \(fade)", column: column, row: rowIndex)
            }
        }
        try grid.write("ground-edge-fade", into: Self.output)
        print("GROUND SHEET: \(Self.output.path)")
    }
}
