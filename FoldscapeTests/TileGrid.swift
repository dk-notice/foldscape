import CoreGraphics
import Foundation
@testable import Foldscape

/// The layout most render sheets share: equal tiles in columns and rows, each under its own
/// caption, with `margin` round and between them. Test-only.
@MainActor
struct TileGrid {
    let tileWidth: Int, tileHeight: Int
    let captionHeight: Int, margin: Int, captionSize: CGFloat
    let canvas: Canvas

    init(columns: Int, rows: Int, tileWidth: Int, tileHeight: Int,
         captionHeight: Int = 20, margin: Int = 8, captionSize: CGFloat = 12) {
        self.tileWidth = tileWidth
        self.tileHeight = tileHeight
        self.captionHeight = captionHeight
        self.margin = margin
        self.captionSize = captionSize
        canvas = Canvas(width: margin + columns * (tileWidth + margin),
                        height: margin + rows * (tileHeight + captionHeight + margin))
    }

    /// Renders `scene` as the window's shaded view (offscreen, so never denoised) into the tile
    /// at `column`, `row`, under `caption`. The scene is rendered as given: clamp it first if needed.
    func render(_ scene: SceneModel, samples: Int, caption: String, column: Int, row: Int) {
        let picture = PixelImage(texture: ReferenceImageTests.renderer.renderOffscreen(
            width: tileWidth, height: tileHeight, samples: samples, scene: scene, debugView: .shaded))
        let x = margin + column * (tileWidth + margin)
        let top = margin + row * (tileHeight + captionHeight + margin)
        canvas.text(caption, x: x, y: top + 2, size: captionSize)
        canvas.image(picture, x: x, y: top + captionHeight)
    }

    /// Writes the sheet as `<name>.png` into `folder`, making the folder if needed.
    func write(_ name: String, into folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try canvas.pixelImage().writePNG(to: folder.appending(path: "\(name).png"))
    }
}
