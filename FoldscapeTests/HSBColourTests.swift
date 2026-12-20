import Testing
@testable import Foldscape

/// The colour sliders' conversion: linear light ↔ hue, saturation, brightness in screen values.
@Suite(.tags(.model))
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

    // MARK: Color wheel

    /// Red on the right, then clockwise (screen y points down): yellow-green below, blue up-left.
    @Test func wheelAnglesAreHues() {
        var c = HSBColour(hue: 0.5, saturation: 0, brightness: 0.8)
        c.setWheelPoint([1, 0])
        #expect(abs(c.hue) < 1e-12 && c.saturation == 1)
        c.setWheelPoint([0, 0.5])
        #expect(abs(c.hue - 0.25) < 1e-12 && abs(c.saturation - 0.5) < 1e-12)
        c.setWheelPoint([0, -1])
        #expect(abs(c.hue - 0.75) < 1e-12)
        #expect(c.brightness == 0.8)
    }

    @Test func outsideTheWheelIsItsEdge() {
        var c = HSBColour(hue: 0, saturation: 0, brightness: 1)
        c.setWheelPoint([3, 4])
        #expect(c.saturation == 1)
    }

    /// Dragging through the grey centre keeps the hue instead of jumping to red.
    @Test func centreKeepsTheHue() {
        var c = HSBColour(hue: 0.6, saturation: 0.7, brightness: 1)
        c.setWheelPoint([0, 0])
        #expect(c.saturation == 0)
        #expect(c.hue == 0.6)
    }

    @Test func wheelPointRoundTrips() {
        for hue in stride(from: 0.0, to: 1, by: 0.1) {
            var c = HSBColour(hue: hue, saturation: 0.6, brightness: 0.5)
            let point = c.wheelPoint
            c.setWheelPoint(point)
            #expect(abs(c.hue - hue) < 1e-9 && abs(c.saturation - 0.6) < 1e-9)
        }
    }

    /// Default colours are written as screen colours (step 13a): the swatch shows what was
    /// written, and the stored reflectance is the much smaller linear value.
    @Test func defaultsShowAsWritten() {
        let terracotta = Material.defaultPlaneColours[0]
        let shown = SIMD3(ScreenColour.encode(terracotta.x), ScreenColour.encode(terracotta.y), ScreenColour.encode(terracotta.z))
        #expect(abs(shown.x - 0.70) < 1e-9 && abs(shown.y - 0.25) < 1e-9 && abs(shown.z - 0.14) < 1e-9)
        #expect(abs(terracotta.x - 0.448) < 0.001)
        #expect(abs(HSBColour(linear: Material().light).brightness - 0.82) < 1e-9)
    }
}
