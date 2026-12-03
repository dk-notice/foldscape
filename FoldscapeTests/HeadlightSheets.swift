import Foundation
import Testing
@testable import Foldscape

/// Headlight sheets (steps 29, 29b): one sheet per headlight setting, its values across, and down the
/// sheet five views from inside hollows of sunlit presets, where a headlight is used as a fill
/// light. The new headlight (`Light.headlight`) and its rows were chosen on these: use them
/// again before changing either. Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_HEADLIGHT_SHEETS=1 scripts/test.sh HeadlightSheets
///
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeHeadlight/<setting>.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["HEADLIGHT_SHEETS"] != nil))
struct HeadlightSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeHeadlight")
    static let tileWidth = 300, tileHeight = 200, samples = 64, margin = 8, labelHeight = 20

    /// A view from inside a hollow: a preset, the share of its camera distance to move in to, and
    /// a wide lens. Found by rendering every preset at six distances: some views are part sunlit
    /// (the first, the last two), some lit only by what bounces in.
    static let caves: [(preset: String, distance: Double)] = [
        ("Sierpinski Octahedron", 0.25), ("Sierpinski Octahedron", 0.08), ("Fractal Dodecahedron", 0.25),
        ("Carved Cube", 0.08), ("Megastructure", 0.6),
    ]

    static func headlight(_ change: (inout Light) -> Void) -> Light {
        var light = Light.headlight
        change(&light)
        return light
    }

    /// A lamp as it was before step 29: all round, inverse-square fall-off, brightness 0.5.
    static let bareBulb = headlight { $0.falloff = 1; $0.brightness = 0.5 }

    static let sheets: [(name: String, columns: [(label: String, light: Light?)])] = [
        ("new-and-old", [("no headlight", nil), ("new headlight", .headlight), ("before step 29", bareBulb)]),
        ("fall-off", [1.0, 0.75, 0.5, 0.25, 0].map { falloff in
            ("fall-off \(falloff), brightness 0.5", headlight { $0.falloff = falloff; $0.brightness = 0.5 }) }),
        ("brightness", [0.05, 0.1, 0.25, 0.5, 1, 2].map { brightness in
            ("brightness \(brightness)", headlight { $0.brightness = brightness }) }),
        ("beam-width", [180.0, 140, 100, 70, 45, 20].map { width in
            ("width \(Int(width))°, soft edge 0.5", headlight { $0.beamWidth = width }) }),
        ("distance", [0.0, 0.05, 0.15, 0.3, 0.5, 0.75].map { distance in
            ("distance \(distance), fall-off 0.5", headlight { $0.distanceAhead = distance; $0.falloff = 0.5 }) }),
        ("size", [0.0, 5, 15, 30, 45].map { size in
            ("distance 0.3, fall-off 0.5, size \(Int(size))°", headlight { $0.distanceAhead = 0.3; $0.size = size; $0.falloff = 0.5 }) }),
        ("soft-edge", [(100.0, 0.0), (100, 0.3), (100, 1), (70, 0), (70, 0.3), (70, 1)].map { width, edge in
            ("width \(Int(width))°, soft edge \(edge)", headlight { $0.beamWidth = width; $0.beamEdge = edge }) }),
    ]

    @Test func sheets() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let presets = try PresetLibrary.standard.builtInPresets()
        for (name, columns) in Self.sheets {
            let rowHeight = Self.labelHeight + Self.tileHeight + Self.margin
            let canvas = Canvas(width: Self.margin + columns.count * (Self.tileWidth + Self.margin),
                                height: Self.margin + Self.caves.count * rowHeight)
            for (row, cave) in Self.caves.enumerated() {
                var base = try #require(presets.first { $0.name == cave.preset }).scene
                base.camera.distance *= cave.distance
                base.camera.fieldOfView = 60
                for (column, (label, light)) in columns.enumerated() {
                    var scene = base
                    scene.lighting.lights = light.map { [$0] } ?? []
                    let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                        width: Self.tileWidth, height: Self.tileHeight, samples: Self.samples,
                        scene: scene.clamped(), debugView: .shaded))
                    let x = Self.margin + column * (Self.tileWidth + Self.margin)
                    let top = Self.margin + row * rowHeight
                    canvas.text(label, x: x, y: top + 2, size: 13)
                    canvas.image(picture, x: x, y: top + Self.labelHeight)
                }
            }
            try canvas.pixelImage().writePNG(to: Self.output.appending(path: "\(name).png"))
        }
        print("HEADLIGHT SHEETS: \(Self.output.path)")
    }
}
