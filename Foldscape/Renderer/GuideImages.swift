import Metal
import MetalFX

/// The images the denoiser reads beside the colour, one pixel per accumulation pixel.
/// The main kernel writes them from each camera ray's first hit (Shaders/Guides.h). The last
/// two describe a surface's shine (step 30a): for a matte surface no mirror colour, fully rough.
struct GuideImages {
    let depth: MTLTexture
    let motion: MTLTexture
    let normal: MTLTexture
    let albedo: MTLTexture
    let specularAlbedo: MTLTexture
    let roughness: MTLTexture

    static let depthFormat = MTLPixelFormat.r32Float
    static let motionFormat = MTLPixelFormat.rg16Float
    /// Signed: Apple says normals without a sign bit lower the quality.
    static let normalFormat = MTLPixelFormat.rgba16Float
    static let albedoFormat = MTLPixelFormat.rgba16Float
    static let specularAlbedoFormat = MTLPixelFormat.rgba16Float
    static let roughnessFormat = MTLPixelFormat.r16Float

    init?(device: MTLDevice, scaler: any MTLFXTemporalDenoisedScaler,
          width: Int, height: Int) {
        func make(_ format: MTLPixelFormat, _ usage: MTLTextureUsage) -> MTLTexture? {
            device.makeTexture2D(format, width: width, height: height, usage: usage)
        }
        let written: MTLTextureUsage = .shaderWrite
        guard let depth = make(Self.depthFormat, scaler.depthTextureUsage.union(written)),
              let motion = make(Self.motionFormat, scaler.motionTextureUsage.union(written)),
              let normal = make(Self.normalFormat, scaler.normalTextureUsage.union(written)),
              let albedo = make(Self.albedoFormat, scaler.diffuseAlbedoTextureUsage.union(written)),
              let specularAlbedo = make(Self.specularAlbedoFormat, scaler.specularAlbedoTextureUsage.union(written)),
              let roughness = make(Self.roughnessFormat, scaler.roughnessTextureUsage.union(written))
        else { return nil }
        self.depth = depth
        self.motion = motion
        self.normal = normal
        self.albedo = albedo
        self.specularAlbedo = specularAlbedo
        self.roughness = roughness
    }
}
