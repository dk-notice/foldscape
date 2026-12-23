import Foundation
import Testing
@testable import Foldscape

/// Step 17a: every built-in preset and a few stored scene files, rendered small and quick and
/// compared with their own approved PNGs (`ReferenceImages/gallery-<name>.png`, same tolerance as
/// `ReferenceImageTests`). `ReferenceImageTests` checks one scene in detail; this checks that a
/// shader or default change leaves every preset, older files and the blends alone.
///
/// The stored scenes (`FoldscapeTests/Gallery/`) are fixed files, so changing a default never
/// changes them, except where a file leaves something out (which is the point of those):
/// - Fly-around clip: a frozen copy of `docs/clips/fly-around.foldscape` (editing that one doesn't
///   change this), shown at `timelineTime`, between two keys. Its keys hold only
///   cameras, so its shape is today's default `Fractal()`: a new default shape changes it.
/// - Mix halfway: Megastructure blended halfway to Fractal Dodecahedron (the shape morph).
/// - Gradient coloring: pins the gradient whatever the presets do. Wide aperture: exercises strong
///   thin-lens depth of field (`0.06`, stronger than any preset).
/// - Cutout and 4D slice, Hybrid and box fold, Rippled water and grade, Space warp and drivers:
///   frozen feature baselines covering cutouts + cut-face + 4D slicing, iteration schedules + box/
///   sphere folds, rippled water + fog + grade, and space warps + material drivers + emissive boost.
///
/// Every picture is rendered to `outputFolder` each run, with `gallery-contact-sheet.png` showing
/// them all. A picture that differs or has no reference fails, and `gallery-changes.png` shows
/// each such one as old / new / difference. Approve them after showing the owner:
/// `scripts/approve-references.sh` (`docs/howto.md`).
@Suite(.tags(.gpu))
@MainActor
struct GalleryTests {
    static let width = 160
    static let height = 100
    static let samples = 64
    /// Where a scene file with a timeline is shown, in seconds.
    static let timelineTime = 3.0

    static let referenceFolder = ReferenceImageTests.referenceFolder
    static let outputFolder = ReferenceImageTests.outputFolder
    static let prefix = "gallery-"

    /// The presets in menu order, then the stored files by name.
    static func scenes() throws -> [(name: String, scene: SceneModel)] {
        let presets = PresetLibrary.standard.builtInPresets().map { ($0.name, $0.scene) }
        let files = try FileManager.default.contentsOfDirectory(at: referenceFolder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "foldscape" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                let contents = try SceneFile.contents(from: Data(contentsOf: url))
                let scene = contents.timeline.isEmpty ? contents.mixer.applied(to: contents.scene)
                    : contents.timeline.scene(at: timelineTime, over: contents.scene)
                return (url.deletingPathExtension().lastPathComponent, scene)
            }
        return presets + files
    }

    @Test func galleryMatchesReferences() throws {
        let scenes = try Self.scenes()
        let names = scenes.map(\.name)
        #expect(Set(names).count == names.count, "Two gallery scenes share a name (and so one picture): \(names)")
        #expect(scenes.count > 6, "Expected the presets and the stored scenes, found only \(names)")
        try clearOutputFolder()

        var rendered: [(name: String, image: PixelImage)] = []
        var changed: [(name: String, old: PixelImage?, new: PixelImage, difference: PixelImage?)] = []
        for (name, scene) in scenes {
            let texture = ReferenceImageTests.renderer.renderOffscreen(
                width: Self.width, height: Self.height, samples: Self.samples, scene: scene, debugView: .shaded)
            let image = PixelImage(texture: texture)
            rendered.append((name, image))

            guard let reference = PixelImage(contentsOf: Self.referenceFolder.appending(path: "\(Self.prefix)\(name).png")) else {
                changed.append((name, nil, image, nil))
                Issue.record("\(name): no reference picture yet. Render saved in \(Self.outputFolder.path).")
                continue
            }
            guard reference.width == image.width, reference.height == image.height else {
                changed.append((name, reference, image, nil))
                Issue.record("\(name): the reference is \(reference.width)×\(reference.height), the render \(image.width)×\(image.height).")
                continue
            }
            let comparison = ImageComparison(image, reference)
            if !comparison.isWithinTolerance {
                changed.append((name, reference, image, comparison.differenceImage))
                Issue.record("""
                    \(name) differs from its reference: mean difference \(comparison.meanDifference) of 255, \
                    \(comparison.noticeableShare * 100)% of pixels noticeably different.
                    """)
            }
        }

        try contactSheet(rendered).writePNG(to: Self.outputFolder.appending(path: "\(Self.prefix)contact-sheet.png"))
        for (name, _, new, _) in changed {
            try new.writePNG(to: Self.outputFolder.appending(path: "\(Self.prefix)\(name)-actual.png"))
        }
        if !changed.isEmpty {
            try changesSheet(changed).writePNG(to: Self.outputFolder.appending(path: "\(Self.prefix)changes.png"))
            Issue.record("Old / new / difference: \(Self.outputFolder.appending(path: "\(Self.prefix)changes.png").path)")
        }

        // A reference whose scene has gone (a renamed or removed preset) would never be checked again.
        let orphans = try FileManager.default.contentsOfDirectory(atPath: Self.referenceFolder.path)
            .filter { $0.hasPrefix(Self.prefix) && $0.hasSuffix(".png") }
            .map { String($0.dropFirst(Self.prefix.count).dropLast(4)) }
            .filter { !Set(names).contains($0) }
        #expect(orphans.isEmpty, "Reference pictures with no scene, delete them: \(orphans.sorted())")
    }

    /// Only this run's gallery pictures stay in the folder.
    private func clearOutputFolder() throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: Self.outputFolder, withIntermediateDirectories: true)
        for file in try fileManager.contentsOfDirectory(atPath: Self.outputFolder.path) where file.hasPrefix(Self.prefix) {
            try fileManager.removeItem(at: Self.outputFolder.appending(path: file))
        }
    }

    // MARK: Sheets

    static let scale = 2
    static let label = 22
    static let gap = 12

    /// Every picture, four to a row, enlarged, each with its name.
    private func contactSheet(_ pictures: [(name: String, image: PixelImage)]) -> PixelImage {
        let columns = 4
        let cellWidth = Self.width * Self.scale + Self.gap, cellHeight = Self.label + Self.height * Self.scale + Self.gap
        let rows = (pictures.count + columns - 1) / columns
        let canvas = Canvas(width: Self.gap + columns * cellWidth, height: Self.gap + rows * cellHeight)
        for (i, picture) in pictures.enumerated() {
            let x = Self.gap + (i % columns) * cellWidth, y = Self.gap + (i / columns) * cellHeight
            canvas.text(picture.name, x: x, y: y, size: 15)
            canvas.image(picture.image, x: x, y: y + Self.label, scale: Self.scale)
        }
        return canvas.pixelImage()
    }

    /// One row per changed picture: old, new and the difference (8× amplified).
    private func changesSheet(_ rows: [(name: String, old: PixelImage?, new: PixelImage, difference: PixelImage?)]) -> PixelImage {
        let cellWidth = Self.width * Self.scale + Self.gap
        let rowHeight = Self.label + Self.height * Self.scale + Self.gap
        let canvas = Canvas(width: Self.gap + 3 * cellWidth, height: Self.gap + Self.label + rows.count * rowHeight)
        for (column, title) in ["Old (approved)", "New", "Difference ×8"].enumerated() {
            canvas.text(title, x: Self.gap + column * cellWidth, y: Self.gap, size: 15)
        }
        for (i, row) in rows.enumerated() {
            let y = Self.gap + Self.label + i * rowHeight
            canvas.text(row.old == nil ? "\(row.name) (no reference yet)" : row.name, x: Self.gap, y: y, size: 15)
            for (column, image) in [row.old, row.new, row.difference].enumerated() {
                if let image { canvas.image(image, x: Self.gap + column * cellWidth, y: y + Self.label, scale: Self.scale) }
            }
        }
        return canvas.pixelImage()
    }
}
