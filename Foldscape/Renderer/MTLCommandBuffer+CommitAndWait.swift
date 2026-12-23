import Metal

extension MTLCommandBuffer {
    /// Commits and waits for the GPU without blocking the thread. Returns the GPU time taken and,
    /// if the buffer failed, why. The completed handler runs exactly once after `commit()`, so the
    /// continuation resumes once.
    func commitAndWait() async -> (gpuMilliseconds: Double, error: String?) {
        await withCheckedContinuation { continuation in
            addCompletedHandler { @Sendable buffer in
                let error = buffer.status == .error ? (buffer.error?.localizedDescription ?? "unknown error") : nil
                continuation.resume(returning: ((buffer.gpuEndTime - buffer.gpuStartTime) * 1000, error))
            }
            commit()
        }
    }
}
