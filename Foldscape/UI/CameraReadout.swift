import SwiftUI

/// Live camera values (and the fractal's iteration count) in the corner of the viewport:
/// a debug view, and the way to see that every control does what it should.
struct CameraReadout: View {
    let camera: OrbitCamera
    let iterations: Int

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 2) {
            row("position", vector(camera.position))
            row("target", vector(camera.target))
            row("distance", number(camera.distance))
            row("yaw", degrees(camera.yaw))
            row("pitch", degrees(camera.pitch))
            row("field of view", degrees(camera.fieldOfView))
            row("iterations", "\(iterations)  (⌘[ ⌘])")
        }
        .font(.system(size: 11, design: .monospaced))
        .padding(8)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 6))
        .padding(10)
        .allowsHitTesting(false)  // drags over the readout still reach the viewport
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value)
        }
    }

    private func number(_ value: Double) -> String {
        // Fixed decimals for everyday values; scientific once you're very close.
        abs(value) >= 0.001 || value == 0 ? value.formatted(.number.precision(.fractionLength(3)))
                                          : value.formatted(.number.notation(.scientific).precision(.significantDigits(3)))
    }

    private func vector(_ v: SIMD3<Double>) -> String {
        "(\(number(v.x)), \(number(v.y)), \(number(v.z)))"
    }

    private func degrees(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + "°"
    }
}
