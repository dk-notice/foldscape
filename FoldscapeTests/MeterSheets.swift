import Foundation
import Testing
import simd
@testable import Foldscape

/// The Meter's two numbers (step 80): which percentile of the picture counts as its bright end
/// (`ExposureMeter.percentile`) and the screen level it lands at (`ExposureMeter.landing`).
/// One sheet, scenes down (a sky-backed one, specimens on dark backdrops, close-ups, a dark
/// scene with glowing pockets, the default with a bulb far too bright, as a light moved
/// too close is, and shapes on a pure black sky under the moods that make one: the default
/// from further and further away, and gallery close-ups); across, the scene as saved, then
/// as the Meter would leave it for each pair of numbers, each caption with the Exposure it
/// gives. The first caption also says how much of the picture is lit (not pure black): the
/// Meter reads the lit part only. Use it again before changing either
/// number. Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_METER_SHEETS=1 scripts/test.sh MeterSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeMeter/meter.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["METER_SHEETS"] != nil))
struct MeterSheets {
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeMeter")
    /// (percentile, landing) pairs, in column order.
    static let candidates: [(percentile: Double, landing: Double)] =
        [(0.99, 0.70), (0.99, 0.80), (0.99, 0.90), (0.99, 0.95), (0.999, 0.90)]

    static func scenes() throws -> [(name: String, scene: SceneModel)] {
        var hot = SceneModel()
        let reach = simd_length(hot.camera.position - hot.placement.position)
        var bulb = Light.bulb(for: hot.lighting, reach: reach)
        bulb.brightness *= 12
        hot.lighting.lights = [bulb]
        // On pure black: black is no part of what the Meter reads, so the shape's share of the
        // picture must not move its Exposure. The default from 1, 4, 5 and 6 times as far
        // shrinks from a third of the picture to under a hundredth of it, across the 1 % the
        // percentile leaves above itself.
        func onBlack(_ name: String, _ base: SceneModel, _ mood: LightingMood,
                     distance: Double = 1) -> (name: String, scene: SceneModel) {
            var scene = base
            scene.lighting = base.lighting.applying(mood)
            scene.camera.distance *= distance
            let far = distance == 1 ? "" : String(format: ", %g× far", distance)
            return ("\(name), \(mood.name.replacing("Macro ", with: "").replacing(" Coral", with: ""))\(far)", scene.clamped())
        }
        let softbox = try MoodSheets.scenes(withWax: false), backlit = try MoodSheets.scenes(withWax: true)
        let black: [(name: String, scene: SceneModel)] =
            [1, 4, 5, 6].map { onBlack("Default", SceneModel(), .pureBlack, distance: $0) }
            + [onBlack("Default", SceneModel(), .macroSoftbox)]
            + softbox.prefix(3).map { onBlack($0.name, $0.scene, .macroSoftbox) }
            + backlit.prefix(3).map { onBlack($0.name, $0.scene, .backlitCoral) }
        return [("Default", SceneModel()),
                ("Default, bulb ×12", hot.clamped()),
                ("Fractal Dodecahedron", try .builtInPreset("Fractal Dodecahedron")),
                ("Sierpinski Octahedron", try .builtInPreset("Sierpinski Octahedron")),
                ("Brain Coral", try .builtInPreset("Brain Coral")),
                ("Salt Garden", try .builtInPreset("Salt Garden")),
                ("Bioluminescent Cavern", try .builtInPreset("Bioluminescent Cavern")),
                ("Night Lantern", try .builtInPreset("Night Lantern"))] + black
    }

    /// Each tile is rendered `scale` times its size and metered as the window meters (a
    /// half-size copy, each pixel the average of four), then shrunk: a small render of a lacy
    /// shape is a different picture to a meter, its holes already blended into its faces.
    static let scale = 4

    @Test func sheet() throws {
        let scenes = try Self.scenes()
        let renderer = ReferenceImageTests.renderer
        let samples = 48
        let grid = TileGrid(columns: Self.candidates.count + 1, rows: scenes.count,
                            tileWidth: 300, tileHeight: 200, captionSize: 12)
        let width = grid.tileWidth * Self.scale, height = grid.tileHeight * Self.scale
        for (row, (name, base)) in scenes.enumerated() {
            // One render a scene: the Meter only changes how it is shown.
            let accumulation = renderer.renderAccumulation(width: width, height: height,
                                                           samples: samples, scene: base, debugView: .shaded)
            let sums = accumulation.rgbaFloats()
            var halved = [Float](repeating: 0, count: (width / 2) * (height / 2) * 4)
            for y in 0..<height / 2 {
                for x in 0..<width / 2 {
                    for channel in 0..<3 {
                        var sum: Float = 0
                        for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
                            sum += sums[4 * ((2 * y + dy) * width + 2 * x + dx) + channel]
                        }
                        halved[4 * (y * (width / 2) + x) + channel] = sum / Float(4 * samples)
                    }
                }
            }
            let light = ExposureMeter.brightnesses(rgba: halved)
            let lit = 100 * Double(light.count(where: { $0 > 0 })) / Double(max(light.count, 1))
            var columns = [(String(format: lit < 10 ? "%@: %+.2f EV saved, %.1f %% lit" : "%@: %+.2f EV saved, %.0f %% lit",
                                   name, base.post.exposure, lit),
                            base.post.exposure)]
            for (percentile, landing) in Self.candidates {
                guard let brightEnd = ExposureMeter.brightEnd(of: light, percentile: percentile) else { continue }
                // The light is read before Exposure, so these stops are the Exposure itself.
                let exposure = ExposureMeter.stops(toLand: brightEnd, toneMap: base.post.toneMap, landing: landing)
                    .clamped(to: Post.exposureRange)
                columns.append((String(format: "p%g lands at %.2f: %+.2f EV", percentile * 100, landing, exposure), exposure))
            }
            for (column, (caption, exposure)) in columns.enumerated() {
                var scene = base
                scene.post.exposure = exposure
                let picture = PixelImage(texture: renderer.presentOffscreen(accumulation, samples: samples,
                                                                            scene: scene, debugView: .shaded))
                    .shrunk(by: Self.scale)
                let x = grid.margin + column * (grid.tileWidth + grid.margin)
                let top = grid.margin + row * (grid.tileHeight + grid.captionHeight + grid.margin)
                grid.canvas.text(caption, x: x, y: top + 2, size: grid.captionSize)
                grid.canvas.image(picture, x: x, y: top + grid.captionHeight)
            }
            // One line a scene for a table of what the Meter gives (build/test.log).
            print("METER ROW: " + columns.map(\.0).joined(separator: " | "))
        }
        try grid.write("meter", into: Self.output)
        print("METER SHEET: \(Self.output.path)")
    }
}
