import Foundation
import simd
import Testing
@testable import Foldscape

/// The symmetry picker's maths (Model/Symmetry, docs/math.md "Symmetry"), checked on the CPU
/// with the shader's fold: the planes sort every point into the wedge, each centre place is
/// a corner (or the truncation point) of the wedge, and its copies under the symmetry are the
/// vertices of the polyhedron the menu names.
@Suite(.tags(.model))
nonisolated struct SymmetryTests {
    /// The shader's fold, in Double: mirror p to the side n faces.
    static func fold(_ p: SIMD3<Double>, _ n: SIMD3<Double>) -> SIMD3<Double> {
        p - 2 * min(0, simd_dot(p, n)) * n
    }

    /// `foldThroughPlanes` in DistanceEstimate.h: passes through the planes until one mirrors nothing.
    static func foldIntoWedge(_ point: SIMD3<Double>, _ planes: [FoldPlane], passes: Int) -> SIMD3<Double> {
        var p = point
        for _ in 0..<passes {
            let before = p
            for plane in planes { p = fold(p, plane.normal) }
            if p == before { break }
        }
        return p
    }

    static func inside(_ p: SIMD3<Double>, _ symmetry: Symmetry) -> Bool {
        symmetry.wedge.allSatisfy { simd_dot(p, $0) >= -1e-9 }
    }

    static func randomDirections(_ count: Int) -> [SIMD3<Double>] {
        var random = SplitMix64(seed: UInt64(count))  // seeded: a failure repeats exactly
        return (0..<count).map { _ in
            simd_normalize(SIMD3(Double.random(in: -1...1, using: &random),
                                 Double.random(in: -1...1, using: &random),
                                 Double.random(in: -1...1, using: &random)) + 1e-9)
        }
    }

    @Test(arguments: Symmetry.allCases)
    func planesSortEveryPointIntoTheWedge(_ symmetry: Symmetry) {
        let misses = Self.randomDirections(5000).filter {
            !Self.inside(Self.foldIntoWedge($0, symmetry.planes, passes: symmetry.foldPasses), symmetry)
        }
        #expect(misses.isEmpty)
    }

    /// Why icosahedral has fold passes: one pass leaves most points outside the wedge.
    @Test func onePassIsNotEnoughForIcosahedral() {
        let points = Self.randomDirections(2000)
        let misses = points.filter {
            !Self.inside(Self.foldIntoWedge($0, Symmetry.icosahedral.planes, passes: 1), .icosahedral)
        }
        #expect(misses.count > points.count / 2)
        #expect(Symmetry.icosahedral.foldPasses == Fractal.foldPassRange.upperBound)
    }

    /// The Wythoff triangle: the icosahedral mirrors meet at 36°, 60° and 90°.
    @Test func icosahedralMirrorAngles() {
        let n = Symmetry.icosahedral.planes.map(\.normal)
        func angle(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double { acos(-simd_dot(a, b)) * 180 / .pi }
        #expect(abs(angle(n[0], n[2]) - 36) < 1e-9)
        #expect(abs(angle(n[1], n[2]) - 60) < 1e-9)
        #expect(abs(angle(n[0], n[1]) - 90) < 1e-9)
        #expect(n.allSatisfy { abs(simd_length($0) - 1) < 1e-12 })
    }

    /// Every copy of the centre under the symmetry: the polyhedron's vertices.
    static func orbit(_ point: SIMD3<Double>, _ symmetry: Symmetry) -> [SIMD3<Double>] {
        var found = [point], queue = [point]
        while let p = queue.popLast() {
            for plane in symmetry.planes {
                let n = plane.normal
                let mirrored = p - 2 * simd_dot(p, n) * n
                if !found.contains(where: { simd_distance($0, mirrored) < 1e-9 }) {
                    found.append(mirrored)
                    queue.append(mirrored)
                }
            }
        }
        return found
    }

    @Test(arguments: Symmetry.allCases)
    func centrePlacesGiveTheNamedPolyhedra(_ symmetry: Symmetry) {
        let vertexCounts: [String: Int] = [
            "Tetrahedron": 4, "Octahedron": 6, "Tetrahedron, turned": 4, "Truncated tetrahedron": 12,
            "Cube": 8, "Cuboctahedron": 12, "Truncated octahedron": 24,
            "Dodecahedron": 20, "Icosidodecahedron": 30, "Icosahedron": 12, "Truncated icosahedron (football)": 60,
        ]
        for place in Symmetry.CentrePlace.allCases {
            let direction = symmetry.centreDirection(place)
            #expect(Self.inside(direction, symmetry), "\(symmetry) \(place) is outside the wedge")
            #expect(Self.orbit(direction, symmetry).count == vertexCounts[symmetry.shapeName(place)],
                    "\(symmetry.shapeName(place))")
        }
    }

    @Test func planesAreNamedBySymmetry() {
        #expect(Symmetry.matching(Fractal()) == .icosahedral)
        #expect(Symmetry.matching(.reference) == .octahedral)
        var edited = Fractal.reference
        edited.planes[2].azimuth += 1
        #expect(Symmetry.matching(edited) == nil)
        var offset = Fractal.reference
        offset.planes[0].offset = 0.25
        #expect(Symmetry.matching(offset) == nil)
        var icosahedral = Fractal.reference.withSymmetry(.icosahedral, centreAt: .face)
        #expect(Symmetry.matching(icosahedral) == .icosahedral)
        icosahedral.foldPasses = 1  // the planes, but not enough passes to complete them
        #expect(Symmetry.matching(icosahedral) == nil)
    }

    /// Step 69b-2: a plane moves one place at a time. The planes fold in order, so a built-in
    /// symmetry's planes in another order are no longer that symmetry's; Split After counts
    /// planes and stays.
    @Test func movingAPlaneSwapsItWithItsNeighbourOnly() {
        var fractal = Fractal().withSymmetry(.octahedral, centreAt: .vertex)
        fractal.foldsTwice = true
        fractal.midFoldSplit = 3
        let before = fractal

        fractal.movePlane(at: 1, by: 1)
        var expected = before.planes
        expected.swapAt(1, 2)
        #expect(fractal.planes == expected)
        #expect(fractal.midFoldSplit == 3)
        #expect(Symmetry.matching(fractal) == nil)
        var others = fractal
        others.planes = before.planes
        #expect(others == before)

        fractal.movePlane(at: 2, by: -1)
        #expect(fractal == before)

        // Past either end there is no neighbour.
        fractal.movePlane(at: 0, by: -1)
        fractal.movePlane(at: before.planes.count - 1, by: 1)
        fractal.movePlane(at: 9, by: -1)
        #expect(fractal == before)
    }

    /// Option-click on one Center tile puts that axis on the Vertex form of the symmetry the
    /// planes have when the reset runs, and leaves the other two alone. The tile used to hand
    /// over the default it was drawn with, an older symmetry's while a clip animates the mirrors.
    @Test func resettingOneAxisOfTheCentreFollowsThePlanesAsTheyAre() {
        for symmetry in Symmetry.allCases {
            var fractal = Fractal().withSymmetry(symmetry, centreAt: .face)
            fractal.centre = [0.3, -0.2, 1.1]
            let target = fractal.defaultCentre
            fractal.resetCentre(\.y)
            #expect(fractal.centre == [0.3, target.y, 1.1])
            fractal.resetCentre(\.x)
            fractal.resetCentre(\.z)
            #expect(fractal.centre == target)
        }
        // As the section's Reset does, an axis off its default by less than the "modified" dot
        // shows stays as it is, and planes edited by hand have no default to go back to.
        var close = Fractal()
        close.centre.x += Fractal.centreNoise / 2
        let before = close
        close.resetCentre(\.x)
        #expect(close == before)
        var custom = Fractal()
        custom.planes[0].offset = 0.2
        custom.centre = [1, 1, 1]
        custom.resetCentre(\.x)
        #expect(custom.centre == [1, 1, 1])
    }

    /// Fractal's Reset puts the centre on the Vertex form of the symmetry the planes have (step
    /// 68b). Before, a cube's planes got the dodecahedron's centre and a lopsided shape.
    @Test func resetPutsTheCentreOnTheActiveSymmetrysVertex() throws {
        for symmetry in Symmetry.allCases {
            var fractal = Fractal().withSymmetry(symmetry, centreAt: .face)
            fractal.centre = [0.3, -0.2, 1.1]
            fractal.scale = 1.9
            let reset = fractal.withDefaults(.fractal)
            #expect(simd_distance(simd_normalize(reset.centre), symmetry.centreDirection(.vertex)) < 1e-12)
            #expect(abs(simd_length(reset.centre) - simd_length(Fractal().centre)) < 1e-12)
            #expect(reset.planes == fractal.planes && reset.scale == Fractal().scale)
            // Resetting twice changes nothing more, so the section's "modified" pill goes out.
            #expect(reset.withDefaults(.fractal) == reset)
        }
        // A centre off its default by less than the "modified" dot shows is left alone, so the
        // Fractal Dodecahedron preset (its stored centre differs in the last digit) gets no
        // undo step that changes nothing.
        let preset = try SceneModel.builtInPreset("Fractal Dodecahedron").fractal
        #expect(preset.centre != Fractal().centre, "the preset's centre is exact now: use another case")
        #expect(preset.withDefaults(.fractal).centre == preset.centre)
        // The default scene's own symmetry gets the default centre itself, bit for bit.
        var standard = Fractal()
        standard.centre = [1, 1, 1]
        #expect(standard.withDefaults(.fractal) == Fractal())
        // Planes edited by hand have no form: the centre stays, the section's other values go back.
        var custom = Fractal()
        custom.planes[0].offset = 0.2
        custom.centre = [1, 1, 1]
        custom.scale = 1.9
        #expect(Symmetry.matching(custom) == nil)
        #expect(custom.withDefaults(.fractal).centre == [1, 1, 1])
        #expect(custom.withDefaults(.fractal).scale == Fractal().scale)
    }

    /// The Form menu (step 69a-1) names the centre's place by its direction, says Custom (nil)
    /// for any other, and its pick moves the centre alone.
    @Test func theCentresFormIsNamedByItsDirectionAndPickedAlone() {
        for symmetry in Symmetry.allCases {
            for place in Symmetry.CentrePlace.allCases {
                var fractal = Fractal().withSymmetry(symmetry, centreAt: place)
                #expect(symmetry.place(of: fractal.centre) == place)
                // A longer or shorter centre is the same form; one saved to six decimals too.
                #expect(symmetry.place(of: fractal.centre * 0.4) == place)
                let rounded = SIMD3<Double>((0..<3).map { (fractal.centre[$0] * 1e6).rounded() / 1e6 })
                #expect(symmetry.place(of: rounded) == place)
                // Picking a form keeps the planes and extra fold passes; picking a symmetry doesn't.
                fractal.foldPasses = Fractal.foldPassRange.upperBound
                let other = Symmetry.CentrePlace.allCases.first { $0 != place }!
                var moved = fractal.withCentre(at: other, of: symmetry)
                #expect(symmetry.place(of: moved.centre) == other)
                #expect(abs(simd_length(moved.centre) - simd_length(fractal.centre)) < 1e-12)
                moved.centre = fractal.centre
                #expect(moved == fractal)
            }
            #expect(symmetry.place(of: .zero) == nil)
        }
        // The default scene is the dodecahedron: icosahedral, Vertex.
        #expect(Symmetry.icosahedral.place(of: Fractal().centre) == .vertex)
        var nudged = Fractal()
        nudged.centre.y += 0.025
        #expect(Symmetry.icosahedral.place(of: nudged.centre) == nil)
    }

    @Test func pickingKeepsEverythingButPlanesPassesAndCentreDirection() {
        var fractal = Fractal()
        fractal.scale = 2.4
        let picked = fractal.withSymmetry(.icosahedral, centreAt: .vertex)
        #expect(picked.planes == Symmetry.icosahedral.planes)
        #expect(picked.foldPasses == 5)
        #expect(abs(simd_length(picked.centre) - simd_length(fractal.centre)) < 1e-12)
        #expect(simd_distance(simd_normalize(picked.centre), Symmetry.icosahedral.centreDirection(.vertex)) < 1e-12)
        var rest = picked
        rest.planes = fractal.planes
        rest.foldPasses = fractal.foldPasses
        rest.centre = fractal.centre
        #expect(rest == fractal)
        // A centre at the origin has no length to keep: it takes the presets' √3.
        fractal.centre = .zero
        #expect(abs(simd_length(fractal.withSymmetry(.octahedral, centreAt: .face).centre) - 3.0.squareRoot()) < 1e-12)
    }

    @Test func foldPassesLoadAndClamp() throws {
        let missing = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5 } } }"#
        #expect(try SceneFile.scene(from: Data(missing.utf8)).fractal.foldPasses == Fractal().foldPasses)
        for (written, read) in [(0, 1), (9, 5), (3, 3)] {
            let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "foldPasses": \#(written) } } }"#
            #expect(try SceneFile.scene(from: Data(json.utf8)).fractal.foldPasses == read)
        }
    }

    /// The gallery presets carry their symmetry (the app's own copies of Foldscape/Presets).
    @Test func galleryPresetsHaveTheirSymmetry() {
        let presets = PresetLibrary.standard.builtInPresets()
        let expected: [String: Symmetry] = [
            "Sierpinski Octahedron": .octahedral,
            "Fractal Dodecahedron": .icosahedral,
            "Night Lantern": .icosahedral,
            "East Gate": .octahedral,
            "House of Windows": .octahedral,
            "Porcelain 4D": .octahedral,
            "Sleeping Quarter": .octahedral,
            "Spiral Oculus": .octahedral,
            "The Bellows": .octahedral,
            "The Stepwell": .octahedral,
        ]
        for (name, symmetry) in expected {
            let preset = presets.first { $0.name == name }
            #expect(preset != nil, "\(name) missing")
            if let preset { #expect(Symmetry.matching(preset.scene.fractal) == symmetry, "\(name)") }
        }
    }
}

/// The shader's repeated folds (the `foldsRepeat` pipelines) on the GPU: three planes with
/// 2 passes must give exactly the shape of the same three planes listed twice with 1 pass,
/// which runs the single-pass pipeline. A pass that mirrors nothing leaves p bit-for-bit
/// unchanged, so the early stop can't make a difference. The Normals view depends only on
/// the shape (the colours would differ: six planes have six palette slots).
@Suite(.tags(.gpu))
@MainActor
struct FoldPassesRenderTests {
    @Test func twoPassesEqualPlanesListedTwice() {
        var scene = SceneModel()
        scene.camera = OrbitCamera(target: [0, 0, 0], distance: 5, yaw: -126, pitch: 24, fieldOfView: 42)
        scene.fractal = Fractal(iterations: 8, preTransform: FractalTransform(), postTransform: FractalTransform(),
                                scale: 2.6, centre: [1, 1, 1], shape: BaseShape(size: 0.45))
            .withSymmetry(.icosahedral, centreAt: .face)
        var twice = scene
        twice.fractal.planes += twice.fractal.planes
        twice.fractal.foldPasses = 1
        scene.fractal.foldPasses = 2

        let renderer = ReferenceImageTests.renderer
        let repeated = PixelImage(texture: renderer.renderOffscreen(width: 160, height: 120, scene: scene, debugView: .normals))
        let listed = PixelImage(texture: renderer.renderOffscreen(width: 160, height: 120, scene: twice, debugView: .normals))
        var onePass = scene
        onePass.fractal.foldPasses = 1
        let single = PixelImage(texture: renderer.renderOffscreen(width: 160, height: 120, scene: onePass, debugView: .normals))

        #expect(repeated.bytes == listed.bytes)
        #expect(repeated.bytes != single.bytes)  // the second pass really ran
    }
}
