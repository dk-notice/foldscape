import Foundation
import Testing
@testable import Foldscape

/// Render sheets for the Fractal section's four numbers (step 69a-2; UI-005 to UI-008 of
/// `docs/research/inspector-review.md`): what each Iterations count looks like, how much the
/// picture changes over a small stretch of Scale and of Center Y, and where the tiles of four
/// candidate Softness bars fall. Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_FRACTAL_RANGE_SHEETS=1 scripts/test.sh FractalRangeSheets
///
/// Writes `FoldscapeFractalRanges/iterations.png`, `scale.png`, `center-y.png`,
/// `softness-dodecahedron.png` and `softness-brain-coral.png` under the temporary folder, and
/// prints how many pixels each Fractal number changes at 0 iterations.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["FRACTAL_RANGE_SHEETS"] != nil))
struct FractalRangeSheets {
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeFractalRanges")
    static let tileWidth = 300, tileHeight = 200, samples = 64

    /// The two scenes the review judged on: the default shape and a soft, organic one.
    static func scenes() throws -> [(name: String, scene: SceneModel)] {
        [("Fractal Dodecahedron", SceneModel()), ("Brain Coral", try SceneModel.builtInPreset("Brain Coral"))]
    }

    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...4)))
    }

    /// One sheet: a row per scene, a tile per value.
    static func sheet(_ name: String, label: String, values: [Double], closeUp: [Double] = [1, 1],
                      set: (inout SceneModel, Double) -> Void) throws {
        let scenes = try scenes()
        let grid = TileGrid(columns: values.count, rows: scenes.count, tileWidth: tileWidth, tileHeight: tileHeight)
        for (row, base) in scenes.enumerated() {
            for (column, value) in values.enumerated() {
                var scene = base.scene
                scene.camera.distance *= closeUp[row]
                set(&scene, value)
                grid.render(scene.clamped(), samples: samples,
                            caption: "\(base.name): \(label) \(number(value))", column: column, row: row)
            }
        }
        try grid.write(name, into: output)
    }

    /// UI-005: the counts the review named. The Dodecahedron from a close-up, where the finer
    /// levels show; Brain Coral's own view is one already (closer, the camera is inside it).
    @Test func iterations() throws {
        try Self.sheet("iterations", label: "Iterations", values: [0, 1, 3, 8, 12, 20], closeUp: [0.6, 1]) {
            $0.fractal.iterations = Int($1)
        }
        print("FRACTAL RANGE SHEETS: \(Self.output.path)")
    }

    /// UI-005: which settings still change the picture with no iterations at all. Printed, not
    /// drawn: a setting that does nothing changes no pixel.
    @Test func whatChangesAtZeroIterations() throws {
        let changes: [(String, (inout SceneModel) -> Void)] = [
            ("Scale 1.5", { $0.fractal.scale = 1.5 }),
            ("Center Y 0.5", { $0.fractal.centre.y = 0.5 }),
            ("Softness 0.3", { $0.fractal.foldSmoothness = 0.3 }),
            ("Radial color", { $0.material.gradientSource = .radial }),
        ]
        func render(_ scene: SceneModel) -> PixelImage {
            PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
                width: Self.tileWidth, height: Self.tileHeight, samples: 16, scene: scene.clamped(), debugView: .shaded))
        }
        for base in try Self.scenes() {
            var zero = base.scene
            zero.fractal.iterations = 0
            let before = render(zero)
            for (name, change) in changes {
                var scene = zero
                change(&scene)
                let after = render(scene)
                let changed = stride(from: 0, to: before.bytes.count, by: 4).count {
                    before.bytes[$0..<$0 + 3] != after.bytes[$0..<$0 + 3]
                }
                print("AT ZERO ITERATIONS, \(base.name): \(name) changes \(changed) of \(before.width * before.height) pixels")
            }
        }
    }

    /// UI-006: 1.75 to 1.85 in steps of 0.02 (two points of a scrub at 0.01 a point), then
    /// 1.80 to 1.81 in steps of 0.002 (two points with Option held).
    @Test func scale() throws {
        let coarse = stride(from: 1.75, through: 1.8501, by: 0.02).map { $0 }
        let fine = stride(from: 1.80, through: 1.8101, by: 0.002).map { $0 }
        try Self.sheet("scale", label: "Scale", values: coarse) { $0.fractal.scale = $1 }
        try Self.sheet("scale-fine", label: "Scale", values: fine) { $0.fractal.scale = $1 }
    }

    /// UI-007: Center Y moved from where each scene has it (0 on the Dodecahedron, 1 on Brain
    /// Coral) in steps of 0.025, the nudge the review asked for.
    @Test func centreY() throws {
        let values = stride(from: -0.1, through: 0.1001, by: 0.025).map { ($0 * 1000).rounded() / 1000 }
        try Self.sheet("center-y", label: "Center Y moved by", values: values) { $0.fractal.centre.y += $1 }
    }

    /// UI-008: seven places evenly spaced along each candidate bar, as `RangeSheets` draws a
    /// bar: tiles that look evenly different mean the bar spreads its values well.
    @Test func softness() throws {
        let places = (0...6).map { Double($0) / 6 }
        let bars: [(String, [Double])] = [
            ("today: 0–0.6, middle 0.15", places.map { 0.6 * $0 * $0 }),
            ("shorter: 0–0.3, middle 0.075", places.map { 0.3 * $0 * $0 }),
            ("steeper: 0–0.6, middle 0.075", places.map { 0.6 * $0 * $0 * $0 }),
            ("shorter and straight: 0–0.3, middle 0.15", places.map { 0.3 * $0 }),
        ]
        for base in try Self.scenes() {
            let grid = TileGrid(columns: places.count, rows: bars.count, tileWidth: Self.tileWidth, tileHeight: Self.tileHeight)
            for (row, bar) in bars.enumerated() {
                for (column, value) in bar.1.enumerated() {
                    var scene = base.scene
                    scene.fractal.foldSmoothness = value
                    grid.render(scene.clamped(), samples: Self.samples,
                                caption: "\(bar.0): \(Self.number(value))", column: column, row: row)
                }
            }
            let file = base.name == "Brain Coral" ? "softness-brain-coral" : "softness-dodecahedron"
            try grid.write(file, into: Self.output)
        }
    }
}
