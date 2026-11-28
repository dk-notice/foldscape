import Testing
@testable import Foldscape

/// The colour sliders' conversion: linear light ↔ hue, saturation, brightness in screen values.
struct HSBColourTests {
    @Test(arguments: [SIMD3<Double>(0.70, 0.25, 0.14), [0.35, 0.50, 0.25], [0.25, 0.38, 0.58],
                      [1, 1, 1], [0, 0, 0], [0.5, 0.5, 0.5], [1, 0, 0], [0.2, 0, 0.9]])
    func roundTripKeepsTheColour(_ colour: SIMD3<Double>) {
        let back = HSBColour(linear: colour).linear
        let error = abs(back - colour)
        #expect(max(error.x, error.y, error.z) < 1e-9)
    }

    @Test func primariesHaveTheirHues() {
        #expect(HSBColour(linear: [1, 0, 0]).hue == 0)
        #expect(abs(HSBColour(linear: [0, 1, 0]).hue - 1.0 / 3) < 1e-12)
        #expect(abs(HSBColour(linear: [0, 0, 1]).hue - 2.0 / 3) < 1e-12)
    }

    /// Brightness is the screen value: linear 0.214 shows as about half brightness.
    @Test func brightnessIsInScreenValues() {
        let grey = HSBColour(linear: [0.214, 0.214, 0.214])
        #expect(abs(grey.brightness - 0.5) < 0.01)
        #expect(grey.saturation == 0)
    }

    /// The sliders can't make a colour that reflects more than all the light.
    @Test func fullSlidersStayWithinReflectance() {
        let c = HSBColour(hue: 0.3, saturation: 1, brightness: 1).linear
        #expect(c.max() <= 1)
        #expect(c.min() >= 0)
    }
}
