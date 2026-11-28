import Metal
import MetalFX

/// The images the denoiser reads beside the colour, one pixel per accumulation pixel.
/// The main kernel writes the first four from each camera ray's first hit (Shaders/Guides.h).
/// The last two describe a shiny surface's highlight; ours are matte, so they're constant
/// and filled once: no highlight colour, fully rough.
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

    init?(device: MTLDevice, commandQueue: MTLCommandQueue, scaler: any MTLFXTemporalDenoisedScaler,
          width: Int, height: Int) {
        func make(_ format: MTLPixelFormat, _ usage: MTLTextureUsage) -> MTLTexture? {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: format, width: width, height: height, mipmapped: false)
            descriptor.usage = usage
            descriptor.storageMode = .private
            return device.makeTexture(descriptor: descriptor)
        }
        let written: MTLTextureUsage = .shaderWrite
        let cleared: MTLTextureUsage = .renderTarget  // filled by a render pass's clear
        guard let depth = make(Self.depthFormat, scaler.depthTextureUsage.union(written)),
              let motion = make(Self.motionFormat, scaler.motionTextureUsage.union(written)),
              let normal = make(Self.normalFormat, scaler.normalTextureUsage.union(written)),
              let albedo = make(Self.albedoFormat, scaler.diffuseAlbedoTextureUsage.union(written)),
              let specularAlbedo = make(Self.specularAlbedoFormat, scaler.specularAlbedoTextureUsage.union(cleared)),
              let roughness = make(Self.roughnessFormat, scaler.roughnessTextureUsage.union(cleared)),
              let commandBuffer = commandQueue.makeCommandBuffer()
        else { return nil }
        Self.fill(specularAlbedo, with: MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1), on: commandBuffer)
        Self.fill(roughness, with: MTLClearColor(red: 1, green: 0, blue: 0, alpha: 1), on: commandBuffer)
        commandBuffer.commit()  // the queue runs it before any later frame's work
        self.depth = depth
        self.motion = motion
        self.normal = normal
        self.albedo = albedo
        self.specularAlbedo = specularAlbedo
        self.roughness = roughness
    }

    private static func fill(_ texture: MTLTexture, with colour: MTLClearColor, on commandBuffer: MTLCommandBuffer) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = colour
        pass.colorAttachments[0].storeAction = .store
        commandBuffer.makeRenderCommandEncoder(descriptor: pass)?.endEncoding()
    }
}
