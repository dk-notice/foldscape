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
