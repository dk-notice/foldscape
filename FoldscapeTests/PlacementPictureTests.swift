import Testing
import simd
@testable import Foldscape

/// The fractal placed in the world (step 23c), as the renderer draws it. Moving, turning and
/// enlarging the shape must look exactly like moving the camera the opposite way: the depth view
/// (depth relative to the target's distance, so it doesn't change with size) of the placed shape
/// must match the unplaced shape seen from the camera taken into the fractal's own space.
/// The unplaced picture staying bit for bit as before is the gallery's and reference tests' job.
@Suite(.tags(.gpu))
@MainActor
struct PlacementPictureTests {
    static let renderer = ReferenceImageTests.renderer
    static let width = 160, height = 100

    static func depth(_ scene: SceneModel) -> PixelImage {
        PixelImage(texture: renderer.renderOffscreen(width: width, height: height, scene: scene, debugView: .depth))
    }

    /// Turns about y only, so the camera taken into the fractal's space is still an orbit camera
    /// (a turn about y adds to the azimuth; any other turn would roll it).
    @Test(arguments: [Placement(position: [0.4, -0.3, 0.2], rotation: [0, 35, 0], size: 1),
                      Placement(position: [-1, 0.5, 0], rotation: [0, -120, 0], size: 1.6),
                      Placement(position: [0, 0, 0.3], rotation: [0, 0, 0], size: 0.6)])
    func placingIsMovingTheCameraBack(_ placement: Placement) throws {
        var placed = SceneModel()
        placed.placement = placement
        // Look at the placed shape's middle, from where the default camera looks.
        placed.camera.target = placement.position

        var unplaced = SceneModel()
        let camera = placed.camera
        let toFractal = Rotation.matrix(degrees: placement.rotation).transpose
        unplaced.camera.target = toFractal * (camera.target - placement.position) / placement.size
        unplaced.camera.distance = camera.distance / placement.size
        unplaced.camera.yaw = camera.yaw - placement.rotation.y

        let comparison = ImageComparison(Self.depth(placed), Self.depth(unplaced))
        // Float rounding differs between the two (the point goes through the placement), so a
        // few pixels on silhouette edges may flip; the shape and its depths must not move.
        #expect(comparison.meanDifference <= 0.5, "mean \(comparison.meanDifference)")
        #expect(comparison.noticeableShare <= 0.01, "share \(comparison.noticeableShare)")
        // And the picture isn't empty: the test would pass on two blank skies.
        let unplacedPicture = Self.depth(unplaced)
        let background = unplacedPicture.bytes[0]
        #expect(stride(from: 0, to: unplacedPicture.bytes.count, by: 4).filter { unplacedPicture.bytes[$0] != background }.count
                > Self.width * Self.height / 10)
    }

    /// Unplaced, the uniforms change no float: the matrix is exactly the identity.
    @Test func unplacedUniformsAreExact() {
        let uniforms = PlacementUniforms(Placement())
        #expect(uniforms.toFractal == matrix_identity_float3x3)
        #expect(uniforms.position == .zero && uniforms.size == 1)
    }

    /// Rᵀ / size: the matrix takes a world offset into the fractal's space.
    @Test func uniformsTakeTheWorldIntoTheFractal() {
        let placement = Placement(position: [1, 2, 3], rotation: [20, -40, 70], size: 2)
        let uniforms = PlacementUniforms(placement)
        let inFractal = SIMD3<Double>(0.3, -0.2, 0.5)
        let world = Rotation.matrix(degrees: placement.rotation) * inFractal * placement.size + placement.position
        let back = uniforms.toFractal * (simd_float3(world) - uniforms.position)
        #expect(simd_length(SIMD3<Double>(back) - inFractal) < 1e-5)
    }
}
