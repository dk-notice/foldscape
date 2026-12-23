import Foundation
import Testing
@testable import Foldscape

/// Shape-morph sheets (step 49): renders 0 %, 25 %, 50 %, 75 % and 100 % mixes between pairs of
/// symmetries and presets to verify morphs stay solid across the crossfade.
/// Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_MORPH_SHEETS=1 scripts/test.sh MorphSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeMorphs/symmetry-morphs.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MORPH_SHEETS"] != nil))
struct MorphSheets {
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeMorphs")

    @Test func symmetryMorphs() throws {
        let base = SceneModel()
        var offsetDodeca = base
        offsetDodeca.fractal.planes[0].offset = -0.25
        offsetDodeca.fractal.planes[1].offset = -0.15
        offsetDodeca.camera.distance *= 1.6

        var tetrahedral = base
        tetrahedral.fractal = tetrahedral.fractal.withSymmetry(.tetrahedral, centreAt: .vertex)
        let pairs: [(title: String, a: SceneModel, b: SceneModel)] = [
            ("Default → Sierpinski Octahedron", base, try SceneModel.builtInPreset("Sierpinski Octahedron")),
            ("Default → Gossamer Cage", base, try SceneModel.builtInPreset("Gossamer Cage")),
            ("Default → Shakudo Carapace", base, try SceneModel.builtInPreset("Shakudo Carapace")),
            ("Default → Undertow", base, try SceneModel.builtInPreset("Undertow")),
            ("Default → Verdigris", base, try SceneModel.builtInPreset("Verdigris")),
            ("Default → Tetrahedral", base, tetrahedral),
            ("Default → Brain Coral", base, try SceneModel.builtInPreset("Brain Coral")),
            ("Octahedron → Tetrahedral",
             try SceneModel.builtInPreset("Sierpinski Octahedron"),
             tetrahedral),
            ("Plane offsets (-0.25, -0.15) → Default", offsetDodeca, base),
        ]

        let amounts = [0.0, 0.25, 0.5, 0.75, 1.0]
        let grid = TileGrid(columns: amounts.count, rows: pairs.count, tileWidth: 240, tileHeight: 160)
        for (row, pair) in pairs.enumerated() {
            for (column, amount) in amounts.enumerated() {
                let mixed = Mixer(b: Mixer.Channel(name: "B", from: pair.b), amount: amount).applied(to: pair.a)
                let caption = column == 0 ? "\(pair.title) (0%)" : "\(Int(amount * 100))%"
                grid.render(mixed, samples: 64, caption: caption, column: column, row: row)
            }
        }
        try grid.write("symmetry-morphs", into: Self.output)
        print("MORPH SHEETS: \(Self.output.path)")
    }
}
