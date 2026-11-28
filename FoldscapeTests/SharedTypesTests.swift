import Testing

/// Metal lays out FrameUniforms as: resolution (uint2, 8 bytes) at offset 0, time (float)
/// at offset 8, padded to 16 bytes. If Swift ever disagrees, the GPU reads garbage.
struct SharedTypesTests {
    @Test func frameUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.resolution) == 0)
        #expect(MemoryLayout<FrameUniforms>.offset(of: \.time) == 8)
        #expect(MemoryLayout<FrameUniforms>.stride == 16)
    }
}

/// Metal's float3 is 16 bytes (padded to 4 floats) and 16-byte aligned, and simd_float3
/// matches it. So each vector takes 16 bytes, the float lands at 64, and the struct
/// rounds up to 80.
struct CameraUniformsLayoutTests {
    @Test func cameraUniformsMatchesMetalLayout() {
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.position) == 0)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.forward) == 16)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.right) == 32)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.up) == 48)
        #expect(MemoryLayout<CameraUniforms>.offset(of: \.tanHalfFieldOfView) == 64)
        #expect(MemoryLayout<CameraUniforms>.stride == 80)
    }
}
