import Testing

/// Metal lays out FrameUniforms as: resolution (uint2, 8 bytes) at offset 0, time (float)
/// at offset 8, debugView (a 4-byte enum) at 12, 16 bytes in all. If Swift ever disagrees, the GPU reads garbage.
struct SharedTypesTests {
    @Test func frameUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.resolution) == 0)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.time) == 8)
        #expect(MemoryLayout<DebugView>.size == 4)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.debugView) == 12)
        #expect(MemoryLayout<FrameUniforms>.stride == 16)
    }
}

/// Metal's float3 is 16 bytes (padded to 4 floats) and 16-byte aligned, and simd_float3
/// matches it. So each vector takes 16 bytes, the two floats land at 64 and 68, and the
/// struct rounds up to 80.
struct CameraUniformsLayoutTests {
    @Test func cameraUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.position) == 0)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.forward) == 16)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.right) == 32)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.up) == 48)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.tanHalfFieldOfView) == 64)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.targetDistance) == 68)
        #expect(MemoryLayout<CameraUniforms>.stride == 80)
    }
}

/// centre (float3) takes 16 bytes; scale follows at 16; the float2 pairs are 8-byte aligned,
/// at 24 and 32; the struct rounds up to its 16-byte alignment, 48.
struct FractalUniformsLayoutTests {
    @Test func fractalUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.centre) == 0)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.scale) == 16)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.rotationAboutZ) == 24)
        #expect(MemoryLayout<FractalUniforms>.offset(of: \.rotationAboutX) == 32)
        #expect(MemoryLayout<FractalUniforms>.stride == 48)
    }
}
