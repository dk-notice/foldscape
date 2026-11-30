import simd

/// Oklab, a colour space made so that equal steps look equal (Björn Ottosson, "A perceptual
/// color space for image processing", 2020; the matrices are his). The gradient colouring blends
/// its colours here rather than in linear RGB: halfway between teal and magenta stays a bright,
/// saturated colour instead of passing through grey, and brightness changes evenly along a blend.
///
/// x is lightness (0 black … 1 white), y and z the green–red and blue–yellow axes.
/// Input and output are linear-light sRGB, the model's colour space.
nonisolated enum Oklab {
    static func fromLinear(_ c: SIMD3<Double>) -> SIMD3<Double> {
        let l = 0.4122214708 * c.x + 0.5363325363 * c.y + 0.0514459929 * c.z
        let m = 0.2119034982 * c.x + 0.6806995451 * c.y + 0.1073969566 * c.z
        let s = 0.0883024619 * c.x + 0.2817188376 * c.y + 0.6299787005 * c.z
        let l3 = cbrt(l), m3 = cbrt(m), s3 = cbrt(s)
        return [0.2104542553 * l3 + 0.7936177850 * m3 - 0.0040720468 * s3,
                1.9779984951 * l3 - 2.4285922050 * m3 + 0.4505937099 * s3,
                0.0259040371 * l3 + 0.7827717662 * m3 - 0.8086757660 * s3]
    }

    static func toLinear(_ c: SIMD3<Double>) -> SIMD3<Double> {
        let l3 = c.x + 0.3963377774 * c.y + 0.2158037573 * c.z
        let m3 = c.x - 0.1055613458 * c.y - 0.0638541728 * c.z
        let s3 = c.x - 0.0894841775 * c.y - 1.2914855480 * c.z
        let l = l3 * l3 * l3, m = m3 * m3 * m3, s = s3 * s3 * s3
        return [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s]
    }
}
