import CoreGraphics
import CoreText
import Foundation

// Sheets of labelled pictures for the owner to look at (step 15's sample sheets, step 17a's
// gallery). Test-only.

extension PixelImage {
    var cgImage: CGImage {
        var copy = bytes
        return copy.withUnsafeMutableBytes { buffer in
            CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
                .makeImage()!
        }
    }
}

/// A white sheet to paste images and text on, in top-down coordinates.
final class Canvas {
    let width: Int, height: Int
    private let context: CGContext

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue)!
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }

    /// `scale` enlarges small pictures so they can be seen on the sheet.
    func image(_ image: PixelImage, x: Int, y: Int, scale: Int = 1) {
        let w = image.width * scale, h = image.height * scale
        context.draw(image.cgImage, in: CGRect(x: x, y: height - y - h, width: w, height: h))
    }

    func rectangle(x: Int, y: Int, width w: Int, height h: Int) {
        context.setStrokeColor(red: 1, green: 0.1, blue: 0.1, alpha: 1)
        context.setLineWidth(2)
        context.stroke(CGRect(x: x, y: height - y - h, width: w, height: h))
    }

    /// `y` is the top of the text.
    func text(_ string: String, x: Int, y: Int, size: CGFloat, shadow: Bool = false) {
        let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
        func draw(_ colour: CGColor, dx: CGFloat, dy: CGFloat) {
            let attributed = NSAttributedString(string: string, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): colour,
            ])
            let line = CTLineCreateWithAttributedString(attributed)
            context.textPosition = CGPoint(x: CGFloat(x) + dx, y: CGFloat(height - y) - size + dy)
            CTLineDraw(line, context)
        }
        if shadow { draw(CGColor(gray: 0, alpha: 0.8), dx: 2, dy: -2) }
        draw(shadow ? CGColor(gray: 1, alpha: 1) : CGColor(gray: 0, alpha: 1), dx: 0, dy: 0)
    }

    func pixelImage() -> PixelImage {
        let image = context.makeImage()!
        return PixelImage(image: image)!
    }
}
