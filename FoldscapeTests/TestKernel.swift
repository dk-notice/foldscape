import Metal
import os
import Testing
@testable import Foldscape

/// The Metal objects a test kernel (`FoldscapeTests/*Check.metal`) runs on, and the one way to
/// run one: every argument goes to the kernel as a buffer, in the order given, and the output
/// buffer comes after them.
struct TestGPU {
    let device: MTLDevice
    let library: MTLLibrary
    let queue: MTLCommandQueue

    init() throws {
        device = try #require(MTLCreateSystemDefaultDevice())
        library = try device.makeDefaultLibrary(bundle: Bundle(for: TestGPUToken.self))
        queue = try #require(device.makeCommandQueue())
    }

    /// One argument of a test kernel: a value or a list, as the bytes the shader reads.
    struct Argument {
        let bytes: [UInt8]

        /// A single value (a uniforms struct, a count). Padded to its stride, the size Metal
        /// expects of a struct.
        static func value<T>(_ value: T) -> Argument {
            var bytes = [UInt8](repeating: 0, count: MemoryLayout<T>.stride)
            withUnsafeBytes(of: value) { bytes.replaceSubrange(0..<$0.count, with: $0) }
            return Argument(bytes: bytes)
        }

        static func list<T>(_ values: [T]) -> Argument {
            Argument(bytes: values.withUnsafeBytes { Array($0) })
        }
    }

    /// The compiled kernel `name`. `constants`: its function constants, for a kernel that calls
    /// `distanceEstimate()` (`PipelineKey(for: fractal).constantValues`).
    func kernel(_ name: String, constants: MTLFunctionConstantValues? = nil,
                sourceLocation: SourceLocation = #_sourceLocation) throws -> MTLComputePipelineState {
        // One at a time under shader validation, as the app's own compiles are (`CompileLimit`).
        try CompileLimit.shared.run {
            let function = try constants.map { try library.makeFunction(name: name, constantValues: $0) }
                ?? #require(library.makeFunction(name: name), "no test kernel \(name)", sourceLocation: sourceLocation)
            return try device.makeComputePipelineState(function: function)
        }
    }

    /// The kernel `name` compiled once for each key, side by side on background threads. For a
    /// sweep that needs many: compiled one by one where the test runs, they hold the main thread,
    /// and every other test waits. One lane per core, as the renderer compiles its own
    /// (`docs/features/rendering.md`, "Compiling kernels in parallel"); under shader validation
    /// they still leave the main thread free, but compile one at a time (`CompileLimit`).
    func kernels(_ name: String, for keys: Set<PipelineKey>) async throws -> [PipelineKey: MTLComputePipelineState] {
        let keys = Array(keys)
        let built = OSAllocatedUnfairLock<[PipelineKey: Result<MTLComputePipelineState, Error>]>(initialState: [:])
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.global(qos: .userInitiated).async { [device, library] in
                DispatchQueue.concurrentPerform(iterations: keys.count) { index in
                    let key = keys[index]
                    let kernel = Result {
                        try CompileLimit.shared.run {
                            try device.makeComputePipelineState(
                                function: try library.makeFunction(name: name, constantValues: key.constantValues))
                        }
                    }
                    built.withLock { $0[key] = kernel }
                }
                continuation.resume()
            }
        }
        return try built.withLock { try $0.mapValues { try $0.get() } }
    }

    /// Runs `kernel` on `width` × `height` threads and returns what it wrote: `outputCount` values
    /// (one per thread unless given). Fails the test if the GPU job didn't complete.
    func run<Output>(_ kernel: MTLComputePipelineState, _ arguments: [Argument], width: Int, height: Int = 1,
                     outputCount: Int? = nil, as: Output.Type = Output.self,
                     sourceLocation: SourceLocation = #_sourceLocation) throws -> [Output] {
        let count = outputCount ?? width * height
        let output = try #require(device.makeBuffer(length: count * MemoryLayout<Output>.stride, options: .storageModeShared),
                                  sourceLocation: sourceLocation)
        // A buffer each, not setBytes: that takes at most 4 KB. Made before the encoder, so a
        // failure here leaves no encoder open (Metal stops the test host on one).
        let buffers = try arguments.map {
            try #require(device.makeBuffer(bytes: $0.bytes, length: $0.bytes.count, options: .storageModeShared),
                         "an argument with no bytes", sourceLocation: sourceLocation)
        }
        let commandBuffer = try #require(queue.makeCommandBuffer(), sourceLocation: sourceLocation)
        let encoder = try #require(commandBuffer.makeComputeCommandEncoder(), sourceLocation: sourceLocation)
        encoder.setComputePipelineState(kernel)
        for (index, buffer) in buffers.enumerated() { encoder.setBuffer(buffer, offset: 0, index: index) }
        encoder.setBuffer(output, offset: 0, index: arguments.count)
        // The group's size changes how the GPU schedules the threads, not what they compute.
        encoder.dispatchThreads(MTLSize(width: width, height: height, depth: 1),
                                threadsPerThreadgroup: MTLSize(width: min(width, 64), height: 1, depth: 1))
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        try #require(commandBuffer.status == .completed, "the test kernel's GPU job failed: \(String(describing: commandBuffer.error))",
                     sourceLocation: sourceLocation)
        return Array(UnsafeBufferPointer(start: output.contents().bindMemory(to: Output.self, capacity: count), count: count))
    }
}

private final class TestGPUToken {}
