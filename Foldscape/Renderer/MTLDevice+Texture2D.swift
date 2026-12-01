import Metal

extension MTLDevice {
    /// A plain 2D texture, no mipmaps; nil if Metal can't make it (too big, out of memory).
    /// `.private` (GPU only) unless the CPU reads or writes it.
    func makeTexture2D(_ format: MTLPixelFormat, width: Int, height: Int, usage: MTLTextureUsage,
                       storageMode: MTLStorageMode = .private) -> MTLTexture? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: format, width: width, height: height, mipmapped: false)
        descriptor.usage = usage
        descriptor.storageMode = storageMode
        return makeTexture(descriptor: descriptor)
    }
}
