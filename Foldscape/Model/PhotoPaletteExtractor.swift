import CoreGraphics
import Foundation
import ImageIO
import simd

/// Extracts a 3D-safe Oklab gradient palette from an external image file or data using Apple's
/// ImageIO (`CGImageSource`). Images are downsampled to a small thumbnail before pixel sampling,
/// never decoded with a custom parser, and every extracted colour is clamped to restrained 3D
/// linear reflectance (`0.01...0.82`, inside `Material.colourRange`).
nonisolated enum PhotoPaletteExtractor {
    /// Maximum thumbnail dimension decoded from a dropped image.
    static let maxThumbnailSize = 64
    /// Upper bounds on source image headers before decoding, guarding against decompression bombs.
    static let maxSourceDimension = 20_000
    static let maxSourcePixels = 200_000_000
    static let defaultStopCount = 4

    /// Extracts `count` (clamped to `Material.gradientCountRange`) linear RGB colours from a local
    /// image file URL (`.png`, `.jpg`, `.heic`, `.tiff`, `.webp`, etc.). Rejects non-file URLs and
    /// returns `nil` if the file cannot be decoded safely or contains no opaque pixels.
    static func extract(from url: URL, count: Int = defaultStopCount) -> [SIMD3<Double>]? {
        guard url.isFileURL else { return nil }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let options: CFDictionary = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options) else { return nil }
        return extract(from: source, count: count)
    }

    /// Extracts `count` linear RGB colours from encoded image data.
    static func extract(from data: Data, count: Int = defaultStopCount) -> [SIMD3<Double>]? {
        let options: CFDictionary = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options) else { return nil }
        return extract(from: source, count: count)
    }

    private static func extract(from source: CGImageSource, count: Int) -> [SIMD3<Double>]? {
        // Inspect header dimensions before decoding to reject decompression bombs. An image
        // that doesn't say its size is refused too: its size can't be checked.
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let pxW = props[kCGImagePropertyPixelWidth] as? Int,
              let pxH = props[kCGImagePropertyPixelHeight] as? Int,
              pxW > 0, pxH > 0,
              pxW <= maxSourceDimension, pxH <= maxSourceDimension,
              pxW * pxH <= maxSourcePixels else { return nil }
        let thumbOptions: CFDictionary = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxThumbnailSize,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: false,
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions) else {
            return nil
        }
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0, width <= maxThumbnailSize, height <= maxThumbnailSize else {
            return nil
        }

        let bytesPerRow = width * 4
        var rgba = [UInt8](repeating: 0, count: height * bytesPerRow)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: &rgba,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
              )
        else { return nil }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var pixels: [SIMD3<Double>] = []
        pixels.reserveCapacity(width * height)
        for offset in stride(from: 0, to: rgba.count, by: 4) {
            let alpha = rgba[offset + 3]
            guard alpha >= 128 else { continue }
            let invA = 1.0 / Double(alpha)
            let r = (Double(rgba[offset]) * invA).clamped(to: 0...1)
            let g = (Double(rgba[offset + 1]) * invA).clamped(to: 0...1)
            let b = (Double(rgba[offset + 2]) * invA).clamped(to: 0...1)
            let linear = ScreenColour.linear(SIMD3(r, g, b))
            pixels.append(Oklab.fromLinear(linear))
        }
        return extract(fromOklabPixels: pixels, count: count)
    }

    /// Deterministic k-means clustering in Oklab space, sorted dark-to-light and clamped into
    /// restrained 3D reflectance.
    static func extract(fromOklabPixels pixels: [SIMD3<Double>], count: Int = defaultStopCount) -> [SIMD3<Double>]? {
        guard !pixels.isEmpty else { return nil }
        let k = count.clamped(to: Material.gradientCountRange)

        // Seed 0: pick the most colourful mid-tone pixel so key accents aren't lost; fall back to first pixel.
        var first = pixels[0]
        var bestChroma = -1.0
        for p in pixels where p.x >= 0.25 && p.x <= 0.85 {
            let chroma = p.y * p.y + p.z * p.z
            if chroma > bestChroma {
                bestChroma = chroma
                first = p
            }
        }

        // Remaining seeds: deterministic farthest-first traversal in Oklab.
        var centers: [SIMD3<Double>] = [first]
        centers.reserveCapacity(k)
        while centers.count < k {
            var farthest = pixels[0]
            var farthestDist = -1.0
            for p in pixels {
                var minDist = Double.infinity
                for c in centers {
                    let d = simd_distance_squared(p, c)
                    if d < minDist { minDist = d }
                }
                if minDist > farthestDist {
                    farthestDist = minDist
                    farthest = p
                }
            }
            centers.append(farthest)
        }

        // Lloyd iterations in Oklab.
        for _ in 0..<12 {
            var sums = Array(repeating: SIMD3<Double>.zero, count: k)
            var counts = Array(repeating: 0, count: k)
            for p in pixels {
                var bestIndex = 0
                var bestDist = Double.infinity
                for index in 0..<k {
                    let d = simd_distance_squared(p, centers[index])
                    if d < bestDist {
                        bestDist = d
                        bestIndex = index
                    }
                }
                sums[bestIndex] += p
                counts[bestIndex] += 1
            }
            for index in 0..<k where counts[index] > 0 {
                centers[index] = sums[index] / Double(counts[index])
            }
        }

        // Sort dark-to-light for clean Cavity/Orbit progression, and clamp to 3D-safe reflectance.
        centers.sort { $0.x < $1.x }
        return centers.map { lab in
            let safeLab = SIMD3(lab.x.clamped(to: 0.30...0.84), lab.y, lab.z)
            // 0.01…0.82 lies inside `Material.colourRange`, so no second clamp is needed.
            return Oklab.toLinear(safeLab).clampedComponents(to: 0.01...0.82)
        }
    }
}
