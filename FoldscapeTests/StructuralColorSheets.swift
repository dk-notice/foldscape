import Foundation
import Testing
@testable import Foldscape

/// Render sheets for Step 50 (structural coloring & emissive surface light):
/// 1. `gradient-sources.png` — Orbit vs Cavity vs Creases across 4 distinct shapes.
/// 2. `showcase-looks.png` — Obsidian Geode (cavity + ember glow), Kintsugi Basalt (creases + gold),
///    Bioluminescent Cavern (creases + cyan glow), and a smooth 0–100% morph strip between them.
/// 3. `plane-blend.png` — Soft fold-plane blending (0 → 1) in Planes mode across 4 presets.
///
/// Opt-in, not a pass/fail test:
///     TEST_RUNNER_STRUCTURAL_SHEETS=1 scripts/test.sh StructuralColorSheets
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeStructural/`
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["STRUCTURAL_SHEETS"] != nil))
struct StructuralColorSheets {
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeStructural")

    /// Builds an Obsidian Geode candidate: negative plane offset + Cavity gradient + glowing ember core.
    static func obsidianGeode() -> SceneModel {
        var scene = SceneModel()
        scene.fractal.planes[0].offset = -0.22
        scene.lighting.sunBrightness = 0.45
        scene.lighting.skyBrightness = 0.12
        scene.lighting.skyHorizon = [0.06, 0.07, 0.10]
        scene.lighting.skyZenith = [0.02, 0.02, 0.04]
        scene.lighting.bounces = 6
        scene.material.gradientAmount = 1
        scene.material.gradientSource = .cavity
        scene.material.gradientCount = 3
        scene.material.gradientRepeat = 0.7
        scene.material.gradientOffset = 0.0
        scene.material.slopeAmount = 0
        scene.material.gradientColours[0] = ScreenColour.linear([1.0, 0.34, 0.05])
        scene.material.gradientColours[1] = ScreenColour.linear([0.16, 0.15, 0.17])
        scene.material.gradientColours[2] = ScreenColour.linear([0.28, 0.27, 0.30])
        scene.material.gradientEmissions = [6.0, 0, 0, 0, 0]
        scene.material.roughness = 0.85
        return scene
    }

    /// Builds a Kintsugi Basalt candidate: Creases gradient + per-color polished gold veins in matte slate.
    static func kintsugiBasalt() -> SceneModel {
        var scene = SceneModel()
        scene.lighting.sunBrightness = 2.6
        scene.lighting.skyBrightness = 0.35
        scene.lighting.skyHorizon = [0.10, 0.11, 0.14]
        scene.lighting.skyZenith = [0.04, 0.05, 0.08]
        scene.material.gradientAmount = 1
        scene.material.gradientSource = .crease
        scene.material.gradientCount = 3
        scene.material.gradientRepeat = 0.65
        scene.material.gradientOffset = 0.0
        scene.material.slopeAmount = 0
        scene.material.gradientColours[0] = MaterialPreset.gold.colour ?? [1.0, 0.47, 0.07]
        scene.material.gradientColours[1] = ScreenColour.linear([0.20, 0.21, 0.24])
        scene.material.gradientColours[2] = ScreenColour.linear([0.26, 0.27, 0.31])
        scene.material.finishPerColour = true
        scene.material.gradientFinishes = [
            Finish(roughness: 0.2, metal: 1.0),
            .matte, .matte, .matte, .matte,
        ]
        return scene
    }

    /// Builds a Bioluminescent Cavern candidate: close-up macro view + Creases + glowing teal veins.
    static func bioluminescentCavern() -> SceneModel {
        var scene = SceneModel()
        scene.fractal.planes[0].offset = -0.3
        scene.camera.distance *= 0.55
        scene.lighting.sunBrightness = 0.15
        scene.lighting.skyBrightness = 0.08
        scene.lighting.skyHorizon = [0.02, 0.05, 0.08]
        scene.lighting.skyZenith = [0.01, 0.02, 0.04]
        scene.lighting.bounces = 6
        scene.material.gradientAmount = 1
        scene.material.gradientSource = .crease
        scene.material.gradientCount = 3
        scene.material.gradientRepeat = 0.7
        scene.material.slopeAmount = 0
        scene.material.gradientColours[0] = ScreenColour.linear([0.12, 0.92, 0.88])
        scene.material.gradientColours[1] = ScreenColour.linear([0.14, 0.17, 0.22])
        scene.material.gradientColours[2] = ScreenColour.linear([0.22, 0.25, 0.30])
        scene.material.gradientEmissions = [5.0, 0, 0, 0, 0]
        return scene
    }

    @Test func gradientSourcesComparison() throws {
        var geodeShape = SceneModel()
        geodeShape.fractal.planes[0].offset = -0.25
        let oct = try SceneModel.builtInPreset("Sierpinski Octahedron")
        let coral = try SceneModel.builtInPreset("Brain Coral")
        let bases: [(String, SceneModel)] = [
            ("Default", SceneModel()),
            ("Offset Geode", geodeShape),
            ("Octahedron", oct),
            ("Brain Coral", coral),
        ]
        let coreSources: [Material.GradientSource] = [.orbit, .cavity, .crease]
        let grid = TileGrid(columns: coreSources.count, rows: bases.count, tileWidth: 280, tileHeight: 186)
        for (row, (name, base)) in bases.enumerated() {
            for (col, source) in coreSources.enumerated() {
                var scene = base
                scene.material.gradientAmount = 1
                scene.material.gradientSource = source
                scene.material.slopeAmount = 0
                scene.material.gradientCount = 3
                scene.material.gradientRepeat = source == .orbit ? 1.0 : 0.7
                scene.material.gradientColours[0] = ScreenColour.linear([0.95, 0.48, 0.12])
                scene.material.gradientColours[1] = ScreenColour.linear([0.22, 0.26, 0.34])
                scene.material.gradientColours[2] = ScreenColour.linear([0.78, 0.75, 0.68])
                grid.render(scene.clamped(), samples: 64, caption: "\(name): \(source.name)", column: col, row: row)
            }
        }
        try grid.write("gradient-sources", into: Self.output)
        print("STRUCTURAL SHEETS: \(Self.output.path)")
    }

    @Test func expandedDriversAndClampSheet() throws {
        let base = SceneModel()
        let sources = Material.GradientSource.allCases
        let grid = TileGrid(columns: 5, rows: 3, tileWidth: 260, tileHeight: 174)
        for (index, source) in sources.enumerated() {
            var scene = base
            scene.material.gradientAmount = 1
            scene.material.gradientSource = source
            scene.material.slopeAmount = 0
            scene.material.gradientCount = 3
            scene.material.gradientRepeat = (source == .strata || source == .radial) ? 2.0 : 1.0
            scene.material.gradientColours[0] = ScreenColour.linear([0.92, 0.32, 0.10])
            scene.material.gradientColours[1] = ScreenColour.linear([0.16, 0.24, 0.36])
            scene.material.gradientColours[2] = ScreenColour.linear([0.88, 0.85, 0.78])
            grid.render(scene.clamped(), samples: 48, caption: source.name, column: index % 5, row: index / 5)
        }
        // Row 2: Wrap vs Clamp windowing on Cavity & Curvature (pure chalk-white outer faces).
        let clampCases: [(String, Material.GradientSource, Bool, Double, Double)] = [
            ("Cavity Wrap (×2)", .cavity, false, 0.0, 1.0),
            ("Cavity Clamp [0.3, 0.85]", .cavity, true, 0.3, 0.85),
            ("Cavity Clamp [0.5, 1.2]", .cavity, true, 0.5, 1.2),
            ("Curvature Clamp [0.25, 0.75]", .curvature, true, 0.25, 0.75),
            ("Curvature Inverted [0.75, 0.25]", .curvature, true, 0.75, 0.25),
        ]
        for (col, (caption, source, clamp, lo, hi)) in clampCases.enumerated() {
            var scene = base
            scene.material.gradientAmount = 1
            scene.material.gradientSource = source
            scene.material.slopeAmount = 0
            scene.material.gradientCount = 3
            scene.material.gradientRepeat = 2.0
            scene.material.gradientClamp = clamp
            scene.material.gradientMin = lo
            scene.material.gradientMax = hi
            scene.material.gradientColours[0] = ScreenColour.linear([0.88, 0.28, 0.08])
            scene.material.gradientColours[1] = ScreenColour.linear([0.18, 0.26, 0.38])
            scene.material.gradientColours[2] = ScreenColour.linear([0.90, 0.88, 0.84])
            grid.render(scene.clamped(), samples: 48, caption: caption, column: col, row: 2)
        }
        try grid.write("expanded-drivers", into: Self.output)
        print("STRUCTURAL SHEETS: \(Self.output.path)")
    }

    @Test func showcaseAndSourceMorph() throws {
        let geode = Self.obsidianGeode()
        let kintsugi = Self.kintsugiBasalt()
        let cavern = Self.bioluminescentCavern()

        let grid = TileGrid(columns: 5, rows: 2, tileWidth: 260, tileHeight: 174)
        // Row 0: Showcase concepts (Geode, Kintsugi, Cavern, Geode @ emit 2, Geode @ emit 10)
        grid.render(geode, samples: 128, caption: "Obsidian Geode (emit 6)", column: 0, row: 0)
        grid.render(kintsugi, samples: 128, caption: "Kintsugi Basalt (creases)", column: 1, row: 0)
        grid.render(cavern, samples: 128, caption: "Bioluminescent Cavern", column: 2, row: 0)
        var mildGeode = geode; mildGeode.material.gradientEmissions[0] = 2.0
        var hotGeode = geode; hotGeode.material.gradientEmissions[0] = 10.0
        grid.render(mildGeode, samples: 128, caption: "Geode (emit 2)", column: 3, row: 0)
        grid.render(hotGeode, samples: 128, caption: "Geode (emit 10)", column: 4, row: 0)

        // Row 1: Smooth crossfade from Obsidian Geode (Cavity) -> Kintsugi Basalt (Creases)
        for (col, t) in [0.0, 0.25, 0.5, 0.75, 1.0].enumerated() {
            let mixed = SceneModel.blend(geode, kintsugi, t)
            grid.render(mixed.clamped(), samples: 96, caption: "Geode → Kintsugi \(Int(t * 100))%", column: col, row: 1)
        }
        try grid.write("showcase-looks", into: Self.output)
        print("STRUCTURAL SHEETS: \(Self.output.path)")
    }

    @Test func softPlaneBlendComparison() throws {
        let cathedral = try SceneModel.builtInPreset("Cathedral Vault")
        let coral = try SceneModel.builtInPreset("Brain Coral")
        let sandstone = try SceneModel.builtInPreset("Redrock Strata")
        var defaultPlanes = SceneModel()
        defaultPlanes.material.gradientAmount = 0
        defaultPlanes.material.foldDetail = 0.55

        let bases: [(String, SceneModel)] = [
            ("Default (Planes)", defaultPlanes),
            ("Cathedral Vault", cathedral),
            ("Brain Coral", coral),
            ("Redrock Strata", sandstone),
        ]
        let blends = [0.0, 0.2, 0.4, 0.7, 1.0]
        let grid = TileGrid(columns: blends.count, rows: bases.count, tileWidth: 240, tileHeight: 160)
        for (row, (name, base)) in bases.enumerated() {
            for (col, blend) in blends.enumerated() {
                var scene = base
                scene.material.gradientAmount = 0
                scene.material.foldBlend = blend
                grid.render(scene.clamped(), samples: 64, caption: "\(name): blend \(blend)", column: col, row: row)
            }
        }
        try grid.write("plane-blend", into: Self.output)
        print("STRUCTURAL SHEETS: \(Self.output.path)")
    }
}
