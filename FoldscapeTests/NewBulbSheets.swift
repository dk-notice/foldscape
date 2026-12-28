import Foundation
import Testing
import simd
@testable import Foldscape

/// The light **+** adds (step 71b-1): a local bulb where the fill light used to go. One sheet,
/// four scenes of very different sizes down (the camera is 2.2 to 48 units from the shape's
/// middle); across, the sun alone, the directional fill light **+** added until then, a bulb
/// at a fixed distance with a real lamp's fall-off (the first idea: it does nothing on the
/// biggest scene), and the bulb as built (`Light.bulb`: as far out as the camera, fall-off 0)
/// at half, once and twice the fill light's brightness. Use it again before changing
/// `Light.bulb`. Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_NEW_BULB_SHEETS=1 scripts/test.sh NewBulbSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeNewBulb/new-bulb.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["NEW_BULB_SHEETS"] != nil))
struct NewBulbSheets {
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeNewBulb")

    static func scenes() throws -> [(name: String, scene: SceneModel)] {
        [("Default", SceneModel()),
         ("Megastructure", try .megastructureFixture()),
         ("Brain Coral", try .builtInPreset("Brain Coral")),
         ("Sierpinski Octahedron", try .builtInPreset("Sierpinski Octahedron"))]
    }

    @Test func sheet() throws {
        let scenes = try Self.scenes()
        let grid = TileGrid(columns: 6, rows: scenes.count, tileWidth: 300, tileHeight: 200, captionSize: 13)
        for (row, (name, base)) in scenes.enumerated() {
            let reach = simd_length(base.camera.position - base.placement.position)
            let bulb = Light.bulb(for: base.lighting, reach: reach)
            var lamp = bulb
            lamp.localDistance = Light.defaultLocalDistance
            lamp.falloff = 1
            lamp.brightness = 1
            var columns: [(String, [Light])] = [
                ("\(name): sun alone", []),
                ("fill light (+ until now)", [.fill(for: base.lighting)]),
                ("lamp at 3.5, fall-off 1, brightness 1", [lamp]),
            ]
            columns += [0.5, 1, 2].map { share in
                var light = bulb
                light.brightness *= share
                return (String(format: "bulb at %.1f, fall-off 0, brightness %.2f", reach, light.brightness), [light])
            }
            for (column, (caption, lights)) in columns.enumerated() {
                var scene = base
                scene.lighting.lights = lights
                grid.render(scene.clamped(), samples: 96, caption: caption, column: column, row: row)
            }
        }
        try grid.write("new-bulb", into: Self.output)
        print("NEW BULB SHEET: \(Self.output.path)")
    }
}
