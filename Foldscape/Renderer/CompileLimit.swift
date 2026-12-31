import Foundation

/// How many kernels compile at once: no limit of its own in a plain run, one at a time under
/// Metal shader validation.
///
/// Why: every compile of an app goes to one process of Apple's compiler (`MTLCompilerService`),
/// and under shader validation the instrumented kernels are far bigger. Measured 2026-12-30
/// (M4 Max, 64 GB): the tests' kernels took 0.5 to 2.5 GB each compiled alone, and 16 side by
/// side ended the compiler on a failed memory allocation every time, four processes in a row
/// (`docs/features/rendering.md`, "One compile at a time under shader validation").
///
/// Every compile Foldscape starts goes through `CompileLimit.shared.run`: the renderer's compile
/// queue and its compiles on the calling thread, the binary archive's, the denoiser's prepare
/// kernel, and the tests' own kernels (`TestGPU`). A new place that compiles a kernel does too,
/// or it compiles beside the others in a validated run. Outside it: what Apple's frameworks
/// compile for themselves (MetalFX's denoiser, SwiftUI). In that mode a caller on the main
/// thread (a new renderer's fixed kernels, a cache flush) waits for the kernel being compiled.
nonisolated final class CompileLimit: Sendable {
    /// The limit of this process, from how it was launched.
    static let shared = CompileLimit(oneAtATime: validatesShaders(ProcessInfo.processInfo.environment))

    /// Whether Metal's shader validation is on for a process with this environment
    /// (`man MetalValidation`: "Any value other than 0 will enable GPU validation"). A value that
    /// isn't a number counts as on: one compile at a time too many costs time, not a crash.
    static func validatesShaders(_ environment: [String: String]) -> Bool {
        guard let value = environment["MTL_SHADER_VALIDATION"], !value.isEmpty else { return false }
        return Int(value) != 0
    }

    let oneAtATime: Bool
    /// Recursive: a compile that is already inside (the renderer's) may go through a second
    /// gated place (the binary archive's) on the same thread.
    private let lock = NSRecursiveLock()

    init(oneAtATime: Bool) {
        self.oneAtATime = oneAtATime
    }

    /// Runs one compile: at once in a plain run, after the compile before it when one at a time.
    func run<Value>(_ compile: () throws -> Value) rethrows -> Value {
        guard oneAtATime else { return try compile() }
        lock.lock()
        defer { lock.unlock() }
        return try compile()
    }
}
