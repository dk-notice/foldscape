import Foundation

// Angles in degrees (what the inspector shows and files store) and the directions they name.

nonisolated extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
}

nonisolated extension SIMD3 where Scalar == Double {
    /// The unit vector at `azimuth` and `elevation` (degrees), one convention for the camera,
    /// fold planes and the sun (docs/math.md, "The camera"):
    ///   (cos elevation · sin azimuth,  sin elevation,  cos elevation · cos azimuth)
    /// so azimuth 0 faces +z, azimuth 90° faces +x, elevation 90° faces +y.
    init(azimuth: Double, elevation: Double) {
        let a = azimuth.radians, e = elevation.radians
        self.init(cos(e) * sin(a), sin(e), cos(e) * cos(a))
    }

    /// The other way: the azimuth of a direction, in −180…180. Straight up or down it is whatever
    /// crumbs of x and z are left (0 for an exact (0, ±1, 0)).
    var azimuth: Double { atan2(x, z).degrees }

    /// The other way: the elevation of a unit vector, in −90…90. Clamped first, so a vector a crumb
    /// longer than 1 doesn't give NaN.
    var elevation: Double { asin(y.clamped(to: -1...1)).degrees }
}
