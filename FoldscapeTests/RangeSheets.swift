import Foundation
import Testing
@testable import Foldscape

/// Step 28b's range sheets: for one inspector number, a row of small renders at places evenly
/// spaced along its bar, so a bar whose useful values are bunched at one end shows as a row of
/// tiles that look alike (or all blown out). Each number gets a row for the bar as it was before
/// the step, one for the bar as it is now, and the new bar again on a second scene.
/// Not a pass/fail test, and off unless asked for:
///
///     TEST_RUNNER_RANGE_SHEETS=1 scripts/test.sh RangeSheets
///
/// `TEST_RUNNER_RANGE_ROWS=Halo,Fog` renders only the numbers whose name contains one of those.
/// Output: `$(getconf DARWIN_USER_TEMP_DIR)FoldscapeRanges/<number>.png`.
@MainActor
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["RANGE_SHEETS"] != nil))
struct RangeSheets {
    static let renderer = ReferenceImageTests.renderer
    static let output = URL(filePath: NSTemporaryDirectory()).appending(path: "FoldscapeRanges")
    static let tileWidth = 240, tileHeight = 160, samples = 48, places = 7

    /// One inspector number: its bar before and after step 28b, in the units the row shows
    /// (percent for the rows that show percent), and how to put a value into a scene.
    struct Row {
        let name: String
        let before: SliderTravel
        let after: SliderTravel
        /// What the scene needs for the number to show at all (the fog switched on, a headlight added).
        var prepare: (inout SceneModel) -> Void = { _ in }
        let set: (inout SceneModel, Double) -> Void
    }

    nonisolated static func facingTheSun(_ scene: inout SceneModel) {
        // The halo is around the sun: look towards it, from below, so it is in the picture.
        scene.camera.yaw = scene.lighting.sunAzimuth + 180
        scene.camera.pitch = -10
    }

    static let rows: [Row] = [
        Row(name: "Sun brightness", before: .init(range: 0...8), after: .init(range: 0...8, scale: .curved),
            set: { $0.lighting.sunBrightness = $1 }),
        Row(name: "Headlight brightness", before: .init(range: 0...8), after: .init(range: 0...4, scale: .curved),
            prepare: { $0.lighting.lights = [.headlight] },
            set: { $0.lighting.lights[0].brightness = $1 }),
        Row(name: "Fill light brightness", before: .init(range: 0...8), after: .init(range: 0...8, scale: .curved),
            prepare: { $0.lighting.lights = [.fill(for: $0.lighting)] },
            set: { $0.lighting.lights[0].brightness = $1 }),
        Row(name: "Sun size", before: .init(range: 0...15), after: .init(range: 0...15),
            set: { $0.lighting.sunSize = $1 }),
        Row(name: "Sky brightness", before: .init(range: 0...2), after: .init(range: 0...2, scale: .curved),
            set: { $0.lighting.skyBrightness = $1 }),
        Row(name: "Halo", before: .init(range: 0...5), after: .init(range: 0...5),
            prepare: facingTheSun, set: { $0.lighting.haloStrength = $1 }),
        Row(name: "Halo size", before: .init(range: 2...45), after: .init(range: 2...45),
            prepare: facingTheSun, set: { $0.lighting.haloSize = $1 }),
        Row(name: "Fog distance", before: .init(range: 1...200, scale: .logarithmic),
            after: .init(range: 1...1000, scale: .logarithmic),
            prepare: { $0.lighting.fog.isShown = true }, set: { $0.lighting.fog.distance = $1 }),
        Row(name: "Fog hug ground", before: .init(range: 0...4), after: .init(range: 0...4),
            prepare: { $0.lighting.fog.isShown = true; $0.lighting.fog.distance = 5; $0.ground.isShown = true },
            set: { $0.lighting.fog.hug = $1 }),
        Row(name: "Ground height", before: .init(range: -5...5), after: .init(range: -5...5),
            prepare: { $0.ground.isShown = true }, set: { $0.ground.height = $1 }),
        Row(name: "Ground radius", before: .init(range: 0.5...20, scale: .logarithmic),
            after: .init(range: 0.5...50, scale: .logarithmic),
            prepare: { $0.ground.isShown = true; $0.ground.shape = .disc }, set: { $0.ground.radius = $1 }),
        Row(name: "Glow strength", before: .init(range: 0...1), after: .init(range: 0...1, scale: .curved),
            prepare: { $0.post.glow.isShown = true }, set: { $0.post.glow.strength = $1 }),
        Row(name: "Glow size (%)", before: .init(range: 0.1...5, scale: .logarithmic),
            after: .init(range: 0.1...5, scale: .logarithmic),
            prepare: { $0.post.glow.isShown = true }, set: { $0.post.glow.size = $1 / 100 }),
        Row(name: "Aperture (%)", before: .init(range: 0...2), after: .init(range: 0...2),
            set: { $0.lens.aperture = $1 / 100 }),
        Row(name: "Exposure", before: .init(range: -4...4), after: .init(range: -4...4),
            set: { $0.post.exposure = $1 }),
        Row(name: "Vignette", before: .init(range: 0...2), after: .init(range: 0...2),
            set: { $0.post.vignette = $1 }),
        Row(name: "Chromatic aberration (%)", before: .init(range: 0...0.5), after: .init(range: 0...0.5),
            set: { $0.post.chromaticAberration = $1 / 100 }),
        Row(name: "Grain (%)", before: .init(range: 0...10), after: .init(range: 0...5),
            set: { $0.post.grain = $1 / 100 }),
        Row(name: "Lift", before: .init(range: -0.2...0.2), after: .init(range: -0.2...0.2),
            set: { $0.post.grade.all.lift = $1 }),
        Row(name: "Gamma", before: .init(range: 0.5...2, scale: .logarithmic),
            after: .init(range: 0.5...2, scale: .logarithmic),
            set: { $0.post.grade.all.gamma = $1 }),
        Row(name: "Gain", before: .init(range: 0.5...1.5), after: .init(range: 0.5...1.5),
            set: { $0.post.grade.all.gain = $1 }),
        Row(name: "Fold detail", before: .init(range: 0...1), after: .init(range: 0...1),
            set: { $0.material.foldDetail = $1 }),
        Row(name: "Slope amount", before: .init(range: 0...1), after: .init(range: 0...1),
            set: { $0.material.slopeAmount = $1 }),
        Row(name: "Slope angle", before: .init(range: 1...90), after: .init(range: 1...90),
            set: { $0.material.slopeAngle = $1 }),
        Row(name: "Gradient repeat", before: .init(range: 0.1...10), after: .init(range: 0.1...10, scale: .logarithmic),
            set: { $0.material.gradientRepeat = $1 }),
        Row(name: "Position x", before: .init(range: -5...5), after: .init(range: -5...5),
            set: { $0.placement.position.x = $1 }),
    ]

    @Test func sheets() throws {
        try FileManager.default.createDirectory(at: Self.output, withIntermediateDirectories: true)
        let wanted = ProcessInfo.processInfo.environment["RANGE_ROWS"]?.components(separatedBy: ",")
        let second = try #require(PresetLibrary.standard.builtInPresets().first { $0.name == "Megastructure" })
        for row in Self.rows where wanted?.contains(where: { row.name.localizedCaseInsensitiveContains($0) }) ?? true {
            let strips: [(String, SliderTravel, SceneModel)] = [
                ("before, default scene", row.before, SceneModel()),
                ("after, default scene", row.after, SceneModel()),
                ("after, \(second.name)", row.after, second.scene),
            ]
            let labelHeight = 22, margin = 8
            let canvas = Canvas(width: margin + Self.places * (Self.tileWidth + margin),
                                height: margin + strips.count * (2 * labelHeight + Self.tileHeight + margin))
            for (s, (title, travel, base)) in strips.enumerated() {
                let top = margin + s * (2 * labelHeight + Self.tileHeight + margin)
                canvas.text("\(row.name): \(title)", x: margin, y: top + 2, size: 15)
                for place in 0..<Self.places {
                    let value = travel.value(at: Double(place) / Double(Self.places - 1))
                    var scene = base
                    row.prepare(&scene)
                    row.set(&scene, value)
                    let picture = PixelImage(texture: Self.renderer.renderOffscreen(
                        width: Self.tileWidth, height: Self.tileHeight, samples: Self.samples,
                        scene: scene.clamped(), debugView: .shaded))
                    let x = margin + place * (Self.tileWidth + margin)
                    canvas.text(value.formatted(.number.precision(.significantDigits(1...3))),
                                x: x, y: top + labelHeight + 2, size: 14)
                    canvas.image(picture, x: x, y: top + 2 * labelHeight)
                }
            }
            let file = row.name.replacingOccurrences(of: " (%)", with: "").replacingOccurrences(of: " ", with: "-").lowercased()
            try canvas.pixelImage().writePNG(to: Self.output.appending(path: "\(file).png"))
        }
        print("RANGE SHEETS: \(Self.output.path)")
    }
}
