import Metal
import simd

/// Outcome of a viewport zoom probe: the surface point under the cursor (with a small neighborhood
/// fallback for lacy fractal gaps) plus the clearance to the nearest surface ahead of the camera.
nonisolated struct SurfaceProbeResult: Equatable, Sendable {
    var surface: SIMD3<Double>?
    var nearestAhead: Double?
    /// Which way the surface faces at `surface`, when the probe was asked for it (`probeSpot`).
    var normal: SIMD3<Double>?
}

/// Finds the surface under a point of the window: for double-click to focus (step 8), ⌘-double-click
/// to orbit there and scrolling towards the pointer (step 22a), plus surface-aware zoom clearance
/// and lacy-gap neighborhood fallback (step 56).
///
/// It reuses the main kernel and its pipelines (no extra compiling, the same marcher as the
/// picture): tiny `.focusProbe` textures through cameras turned so the center ray is the ray under
/// the pointer. `detailHeight` matches the window's pixel angle so the march stops at the same
/// level of detail the picture shows. The accumulation image is 32-bit float, so distances come
/// back exact.
extension Renderer {
    /// Grid dimension for the cursor neighborhood probe (odd so `(2, 2)` is the exact cursor ray).
    private static let neighborhoodGrid = 5
    /// Row count for the forward-clearance probe covering the central view cone; width scales to
    /// match the viewport's aspect (`CameraRay.h` derives horizontal aspect from texture dimensions).
    private static let aheadGrid = 7
    /// Upper clamp on the forward-clearance grid width so extreme window aspects stay tiny.
    private static let maxAheadWidth = 32
    /// Share of the viewport's field of view covered by the forward-clearance cone.
    private static let aheadFovScale = 0.65

    /// The world point of the surface at image point (`x`, `y`), each 0…1 from the top left, in a
    /// picture `pixelSize` big, seen through the scene's pinhole camera (the lens never moves it).
    /// Uses the exact center ray first and falls back to a tiny 5×5 pixel neighborhood around the
    /// pointer for lacy fractal gaps. Calls `completion` on the main actor with nil for open sky,
    /// with the camera inside the shape, if the GPU can't take the job, or while the shape's
    /// kernel isn't compiled yet (`hasCachedPipeline(for:)`: the caller asks first when it must
    /// tell that from open sky).
    func probeSurface(scene: SceneModel, imageX x: Double, y: Double, pixelSize: SIMD2<Int>,
                      completion: @escaping @MainActor (SIMD3<Double>?) -> Void) {
        runProbe(scene: scene, imageX: x, y: y, pixelSize: pixelSize, includeAhead: false) { result in
            completion(result.surface)
        }
    }

    /// Probes both the cursor's 5×5 neighborhood (`surface`) and an aspect-matched central forward
    /// cone (`nearestAhead`, 7 rows tall) in one command buffer, so zoom-in slows down smoothly near
    /// front edges and catches adjacent strands across lacy fractal gaps.
    func probeZoom(scene: SceneModel, imageX x: Double, y: Double, pixelSize: SIMD2<Int>,
                   completion: @escaping @MainActor (SurfaceProbeResult) -> Void) {
        runProbe(scene: scene, imageX: x, y: y, pixelSize: pixelSize, includeAhead: true, completion: completion)
    }

    /// The surface at an image point with the way it faces there, for a light's picture tools
    /// (step 82): the point `probeSurface` finds, and the normal the Normals view shows there,
    /// rendered through the same tiny camera in the same GPU job, so no kernel changes for it.
    /// The normal is the mean over the probe's taps that landed beside the point (a patch a few
    /// pixels across): on a crinkled surface one pixel's normal can point well off the way the
    /// surface faces as a whole, and a light is placed by that. Nil as `probeSurface`.
    func probeSpot(scene: SceneModel, imageX x: Double, y: Double, pixelSize: SIMD2<Int>) async -> SurfaceSpot? {
        await withCheckedContinuation { continuation in
            runProbe(scene: scene, imageX: x, y: y, pixelSize: pixelSize, includeAhead: false,
                     includeNormal: true) { result in
                guard let point = result.surface, let normal = result.normal else {
                    return continuation.resume(returning: nil)
                }
                continuation.resume(returning: SurfaceSpot(point: point, normal: normal))
            }
        }
    }

    private func runProbe(scene: SceneModel, imageX x: Double, y: Double, pixelSize: SIMD2<Int>,
                          includeAhead: Bool, includeNormal: Bool = false,
                          completion: @escaping @MainActor (SurfaceProbeResult) -> Void) {
        // The window never compiles a kernel itself (docs/features/rendering.md): a scroll or a
        // double-click while the shape's kernel was still compiling in the background compiled
        // it here, on the main thread, and the app hung for seconds. The window's own frame has
        // the compile under way; until it is done there is no picture of this shape to point at.
        guard hasCachedPipeline(for: scene.fractal) else {
            completion(SurfaceProbeResult())
            return
        }
        let camera = scene.camera
        let height = Double(max(pixelSize.y, 1))
        let aspect = Double(pixelSize.x) / height
        let direction = camera.rayDirection(throughImageX: x, y: y, aspect: aspect)
        // Use the camera's own up vector (with an axis fallback) so near-vertical edge rays at
        // high pitch never produce a zero cross product and NaN probe camera axes.
        let rawRight = cross(direction, camera.up)
        let right = length_squared(rawRight) > 1e-12
            ? normalize(rawRight)
            : normalize(cross(direction, abs(direction.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(1, 0, 0)))
        let up = cross(right, direction)

        let n = Self.neighborhoodGrid
        // ~2–7 drawable pixels between adjacent neighborhood taps (about ±4–7 pt on Retina),
        // catching thin lacy strands while keeping open sky cleanly `nil`.
        let spacing = max(2.0, height / 250.0)
        let probeTanHalf = Double(n) * spacing * camera.tanHalfFieldOfView / height
        let detailHeight = Float(Double(n) * spacing)
        let probeCamera = CameraUniforms(
            position: simd_float3(camera.position),
            forward: simd_float3(direction),
            right: simd_float3(right),
            up: simd_float3(up),
            tanHalfFieldOfView: Float(probeTanHalf),
            targetDistance: Float(camera.distance),
            aspect: 1,
            near: Float(camera.nearPlane),
            lensRadius: 0,
            focusDistance: 0,
            bokehBlades: 0,
            bokehRotation: 0)

        let neighborhoodTex = makeAccumulation(width: n, height: n, storageMode: .shared)
        let aheadHeight = Self.aheadGrid
        let aheadWidth = max(1, min(Self.maxAheadWidth, Int((Double(aheadHeight) * aspect).rounded())))
        let aheadTex = includeAhead
            ? makeAccumulation(width: aheadWidth, height: aheadHeight, storageMode: .shared)
            : nil
        let normalTex = includeNormal ? makeAccumulation(width: n, height: n, storageMode: .shared) : nil
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            completion(SurfaceProbeResult())
            return
        }
        encodeSample(into: neighborhoodTex, sampleIndex: 0, on: commandBuffer, scene: scene,
                     debugView: .focusProbe, camera: probeCamera, detailHeight: detailHeight)
        if let normalTex {
            encodeSample(into: normalTex, sampleIndex: 0, on: commandBuffer, scene: scene,
                         debugView: .normals, camera: probeCamera, detailHeight: detailHeight)
        }
        if let aheadTex {
            var aheadCamera = CameraUniforms(camera, lens: scene.lens,
                                             aspect: Double(aheadWidth) / Double(aheadHeight))
            aheadCamera.tanHalfFieldOfView = Float(camera.tanHalfFieldOfView * Self.aheadFovScale)
            aheadCamera.lensRadius = 0
            encodeSample(into: aheadTex, sampleIndex: 0, on: commandBuffer, scene: scene,
                         debugView: .focusProbe, camera: aheadCamera,
                         detailHeight: Float(height * Self.aheadFovScale))
        }

        let origin = camera.position
        nonisolated(unsafe) let neighborhoodResult = neighborhoodTex
        nonisolated(unsafe) let aheadResult = aheadTex
        nonisolated(unsafe) let normalResult = normalTex
        commandBuffer.addCompletedHandler { @Sendable buffer in
            guard buffer.status != .error else {
                Task { @MainActor in completion(SurfaceProbeResult()) }
                return
            }
            var neighborhoodPixels = [SIMD4<Float>](repeating: .zero, count: n * n)
            neighborhoodResult.getBytes(&neighborhoodPixels,
                                        bytesPerRow: n * MemoryLayout<SIMD4<Float>>.stride,
                                        from: MTLRegionMake2D(0, 0, n, n), mipmapLevel: 0)
            let picked = Self.pickNeighborhoodSurface(
                pixels: neighborhoodPixels, grid: n,
                origin: origin, direction: direction, right: right, up: up,
                probeTanHalf: probeTanHalf)
            let surface = picked?.point
            var normal: SIMD3<Double>?
            if let normalResult, let picked {
                var normalPixels = [SIMD4<Float>](repeating: .zero, count: n * n)
                normalResult.getBytes(&normalPixels,
                                      bytesPerRow: n * MemoryLayout<SIMD4<Float>>.stride,
                                      from: MTLRegionMake2D(0, 0, n, n), mipmapLevel: 0)
                normal = Self.meanNormal(distances: neighborhoodPixels, normals: normalPixels, grid: n,
                                         picked: picked, probeTanHalf: probeTanHalf)
            }

            var nearestAhead: Double?
            if let aheadResult {
                var aheadPixels = [SIMD4<Float>](repeating: .zero, count: aheadWidth * aheadHeight)
                aheadResult.getBytes(&aheadPixels,
                                     bytesPerRow: aheadWidth * MemoryLayout<SIMD4<Float>>.stride,
                                     from: MTLRegionMake2D(0, 0, aheadWidth, aheadHeight), mipmapLevel: 0)
                for pixel in aheadPixels {
                    let alongRay = Double(pixel.x)
                    guard alongRay > 0 && alongRay.isFinite else { continue }
                    nearestAhead = min(nearestAhead ?? alongRay, alongRay)
                }
            }
            let outcome = SurfaceProbeResult(surface: surface, nearestAhead: nearestAhead, normal: normal)
            Task { @MainActor in completion(outcome) }
        }
        commandBuffer.commit()
    }

    /// The tap of the neighborhood the probe answers with: its world point, its place in the
    /// grid and how far along its ray the surface is.
    nonisolated private struct PickedTap {
        var point: SIMD3<Double>
        var index: Int
        var alongRay: Double
    }

    /// The Normals view's color back as the normal it was made from (`normalsView()` in
    /// `DebugViews.h`: each axis −1…1 as 0…1, then `decodeSRGB`).
    nonisolated private static func normal(fromNormalsView colour: SIMD4<Float>) -> SIMD3<Double> {
        func encoded(_ linear: Float) -> Double {
            let value = Double(max(linear, 0))
            return value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
        }
        return SIMD3(encoded(colour.x), encoded(colour.y), encoded(colour.z)) * 2 - 1
    }

    /// The mean normal of the taps that hit the surface beside the picked one: those no
    /// farther from it along their rays than the patch is wide there, so a strand behind a
    /// lacy gap doesn't join in. The picked tap's own normal when the others cancel out.
    nonisolated private static func meanNormal(distances: [SIMD4<Float>], normals: [SIMD4<Float>], grid n: Int,
                                               picked: PickedTap, probeTanHalf: Double) -> SIMD3<Double>? {
        let own = normal(fromNormalsView: normals[picked.index])
        guard simd_length(own) > 0.5 else { return nil }
        let patchWidth = 2 * probeTanHalf * picked.alongRay
        var sum = SIMD3<Double>()
        for index in 0..<(n * n) {
            let alongRay = Double(distances[index].x)
            guard alongRay > 0, alongRay.isFinite, abs(alongRay - picked.alongRay) <= patchWidth else { continue }
            let tap = normal(fromNormalsView: normals[index])
            let length = simd_length(tap)
            if length > 0.5 { sum += tap / length }
        }
        return simd_length(sum) > 0.2 ? simd_normalize(sum) : simd_normalize(own)
    }

    /// Picks the exact center pixel if it hit a surface; otherwise searches outward by ring
    /// distance and picks the closest surface hit in the nearest ring that contains one.
    nonisolated private static func pickNeighborhoodSurface(
        pixels: [SIMD4<Float>], grid n: Int,
        origin: SIMD3<Double>, direction: SIMD3<Double>, right: SIMD3<Double>, up: SIMD3<Double>,
        probeTanHalf: Double
    ) -> PickedTap? {
        let center = n / 2
        let centerHit = Double(pixels[center * n + center].x)
        if centerHit > 0 && centerHit.isFinite {
            return PickedTap(point: origin + centerHit * direction, index: center * n + center, alongRay: centerHit)
        }
        var bestRingDist = Int.max
        var bestAlongRay = Double.infinity
        var bestPoint: PickedTap?
        for row in 0..<n {
            for col in 0..<n where !(row == center && col == center) {
                let alongRay = Double(pixels[row * n + col].x)
                guard alongRay > 0 && alongRay.isFinite else { continue }
                let ringDist = (col - center) * (col - center) + (row - center) * (row - center)
                if ringDist < bestRingDist || (ringDist == bestRingDist && alongRay < bestAlongRay) {
                    bestRingDist = ringDist
                    bestAlongRay = alongRay
                    let ndcX = (Double(col) + 0.5) / Double(n) * 2 - 1
                    let ndcY = 1 - (Double(row) + 0.5) / Double(n) * 2
                    let rayDir = normalize(direction + ndcX * probeTanHalf * right + ndcY * probeTanHalf * up)
                    bestPoint = PickedTap(point: origin + alongRay * rayDir, index: row * n + col, alongRay: alongRay)
                }
            }
        }
        return bestPoint
    }
}
