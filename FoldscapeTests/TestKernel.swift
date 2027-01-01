import Metal
import os
import Testing
@testable import Foldscape

/// The Metal objects a test kernel (`FoldscapeTests/*Check.metal`) runs on, and the one way to
/// run one: every argument goes to the kernel as a buffer, in the order given, and the output
/// buffer comes after them.
///
/// Every `TestGPU()` is the same device, library and queue, and a kernel is compiled once for the
/// whole run (`compiled`): until 2027-01-01 each test made its own and compiled afresh, about a
/// thousand compiles a run, on the main thread. Nothing here needs the main actor (Metal's
/// objects may be used from any thread), so a suite that only uses `TestGPU` can be `nonisolated`
/// and run beside the tests that need the main thread.
nonisolated struct TestGPU: Sendable {
    let device: MTLDevice
    let library: MTLLibrary
    let queue: MTLCommandQueue

    private static let shared = Result { try TestGPU(making: ()) }

    init() throws { self = try Self.shared.get() }

    private init(making: Void) throws {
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

    /// A compiled kernel's name and function constants.
    private struct Compiled: Hashable {
        let name: String
        let key: PipelineKey?
    }

    /// Every kernel compiled so far in this run, for any test.
    private static let compiled = OSAllocatedUnfairLock<[Compiled: MTLComputePipelineState]>(initialState: [:])

    /// The compiled kernel `name`, compiled the first time any test asks. `key`: its function
    /// constants, for a kernel that calls `distanceEstimate()` (`PipelineKey(for: fractal)`).
    func kernel(_ name: String, key: PipelineKey? = nil,
                sourceLocation: SourceLocation = #_sourceLocation) throws -> MTLComputePipelineState {
        let wanted = Compiled(name: name, key: key)
        if let known = Self.compiled.withLock({ $0[wanted] }) { return known }
        // Not under the lock: a compile takes up to seconds. Two tests asking at once for a
        // kernel neither has yet both compile it, and macOS's shader cache answers the second.
        // One at a time under shader validation, as the app's own compiles are (`CompileLimit`).
        let built = try CompileLimit.shared.run {
            let function = try key.map { try library.makeFunction(name: name, constantValues: $0.constantValues) }
                ?? #require(library.makeFunction(name: name), "no test kernel \(name)", sourceLocation: sourceLocation)
            return try device.makeComputePipelineState(function: function)
        }
        Self.compiled.withLock { $0[wanted] = built }
        return built
    }

    /// The kernel `name` compiled once for each key, side by side on the renderer's compile
    /// queue. For a sweep that needs many: compiled one by one where the test runs, they hold
    /// that thread. The renderer's queue, not threads of their own, so the two together never
    /// compile more at once than one lane per core (`docs/features/rendering.md`, "Compiling
    /// kernels in parallel"); under shader validation they compile one at a time (`CompileLimit`).
    func kernels(_ name: String, for keys: Set<PipelineKey>) async throws -> [PipelineKey: MTLComputePipelineState] {
        try await withThrowingTaskGroup(of: (PipelineKey, MTLComputePipelineState).self) { group in
            for key in keys {
                group.addTask {
                    try await withCheckedThrowingContinuation { continuation in
                        Renderer.onCompileQueue {
                            continuation.resume(with: Result { (key, try kernel(name, key: key)) })
                        }
                    }
                }
            }
            var built: [PipelineKey: MTLComputePipelineState] = [:]
            for try await (key, kernel) in group { built[key] = kernel }
            return built
        }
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
