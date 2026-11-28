import Foundation
import Testing
@testable import Foldscape

struct FractalTests {
    @Test func iterationsStayInRange() {
        var fractal = Fractal(iterations: 1)
        fractal.changeIterations(by: -5)
        #expect(fractal.iterations == Fractal.iterationRange.lowerBound)
        fractal.changeIterations(by: 100)
        #expect(fractal.iterations == Fractal.iterationRange.upperBound)
    }

    @Test func codableRoundTrip() throws {
        let fractal = Fractal(iterations: 7)
        let data = try JSONEncoder().encode(fractal)
        #expect(try JSONDecoder().decode(Fractal.self, from: data) == fractal)
    }
}
