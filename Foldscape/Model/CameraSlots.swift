import Foundation
import simd

/// Four saved camera angles (`[1–4]`) carried beside the scene in `.foldscape` files so you can
/// bounce between viewpoints without touching the fractal, lights, or materials (step 56).
///
/// Encodes as a compact dictionary of filled 1-based slots (`"1"`…`"4"`) and is omitted from JSON
/// when all four slots are empty, so presets and scenes without slots stay unchanged.
nonisolated struct CameraSlots: Codable, Equatable {
    static let count = 4

    /// Indexed `0..<count` for slots 1…4; `nil` means empty.
    private(set) var slots: [OrbitCamera?] = Array(repeating: nil, count: count)

    init(_ slots: [OrbitCamera?] = Array(repeating: nil, count: count)) {
        var padded = Array(slots.prefix(Self.count))
        while padded.count < Self.count { padded.append(nil) }
        self.slots = padded
    }

    var isEmpty: Bool { slots.allSatisfy { $0 == nil } }

    subscript(index: Int) -> OrbitCamera? {
        get { slots.indices.contains(index) ? slots[index] : nil }
        set {
            guard slots.indices.contains(index) else { return }
            slots[index] = newValue?.clamped()
        }
    }

    func clamped() -> CameraSlots {
        CameraSlots(slots.map { $0?.clamped() })
    }

    /// True when slot `index` holds a camera matching `camera` within scale-aware precision.
    func matches(_ camera: OrbitCamera, at index: Int) -> Bool {
        guard let saved = self[index] else { return false }
        let targetTolerance = 1e-5 * max(1e-6, min(1, saved.distance))
        return simd_distance(saved.target, camera.target) <= targetTolerance
            && abs(saved.distance - camera.distance) <= 1e-5 * saved.distance
            && abs(remainder(saved.yaw - camera.yaw, 360)) < 1e-3
            && abs(saved.pitch - camera.pitch) < 1e-3
            && abs(saved.fieldOfView - camera.fieldOfView) < 1e-3
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode([String: OrbitCamera].self)
        var decoded = Array<OrbitCamera?>(repeating: nil, count: Self.count)
        for (key, camera) in raw {
            if let number = Int(key), (1...Self.count).contains(number) {
                decoded[number - 1] = camera.clamped()
            }
        }
        self.slots = decoded
    }

    func encode(to encoder: Encoder) throws {
        var raw: [String: OrbitCamera] = [:]
        for index in slots.indices {
            if let camera = slots[index] {
                raw[String(index + 1)] = camera
            }
        }
        var container = encoder.singleValueContainer()
        try container.encode(raw)
    }
}
