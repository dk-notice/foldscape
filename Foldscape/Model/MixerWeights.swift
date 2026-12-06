import Foundation

/// How much of the mix each track takes (step 39): B's colors on A's shape is Shape at 0 with
/// the rest at 1. A track's share of B is the mixer's amount times its weight. The tracks are the
/// four B carries (`Mixer.Channel.tracks`); the camera, placement, lens and post always stay A's.
///
/// Weights rather than four separate amounts, so the main slider still sweeps the whole mix and
/// a weight of 0 holds a track at A wherever the slider is. Saved in the mixer only when one
/// isn't 1, so files from before step 39 read as before.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated extension Mixer {
    struct Weights: Codable, Equatable {
        var shape = 1.0
        var surface = 1.0
        var lights = 1.0
        var sky = 1.0

        static let range: ClosedRange<Double> = 0...1

        /// Every track at its full share: the mixer as it was before step 39.
        var areFull: Bool { self == Weights() }

        /// The weight of one of B's tracks; any other track has none.
        subscript(track: Track.Name) -> Double {
            get {
                switch track {
                case .shape: shape
                case .surface: surface
                case .lights: lights
                case .sky: sky
                default: 0
                }
            }
            set {
                switch track {
                case .shape: shape = newValue
                case .surface: surface = newValue
                case .lights: lights = newValue
                case .sky: sky = newValue
                default: break
                }
            }
        }

        init() {}

        /// A field missing from a saved file keeps its default.
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            shape = try c.decodeIfPresent(Double.self, forKey: .shape) ?? 1
            surface = try c.decodeIfPresent(Double.self, forKey: .surface) ?? 1
            lights = try c.decodeIfPresent(Double.self, forKey: .lights) ?? 1
            sky = try c.decodeIfPresent(Double.self, forKey: .sky) ?? 1
        }

        func clamped() -> Weights {
            var weights = self
            for track in Channel.tracks { weights[track] = self[track].clamped(to: Self.range) }
            return weights
        }
    }
}
