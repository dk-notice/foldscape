import Foundation
import os
import Testing
@testable import Foldscape

/// The limit on how many kernels compile at once (`CompileLimit`). A fault one way and the
/// shader-validation run ends Apple's compiler again; the other way and every plain run
/// compiles its kernels one after another, minutes instead of seconds after a shader edit.
@Suite(.tags(.model))
nonisolated struct CompileLimitTests {
    @Test func onlyShaderValidationTurnsTheLimitOn() {
        #expect(!CompileLimit.validatesShaders([:]))
        #expect(!CompileLimit.validatesShaders(["MTL_DEBUG_LAYER": "1"]))
        #expect(!CompileLimit.validatesShaders(["MTL_SHADER_VALIDATION": "0"]))
        #expect(!CompileLimit.validatesShaders(["MTL_SHADER_VALIDATION": "00"]))
        #expect(CompileLimit.validatesShaders(["MTL_SHADER_VALIDATION": "1"]))
    }

    /// Eight threads each run a "compile" that goes through a second gated place, as the
    /// renderer's goes through the binary archive's. (A limit that isn't recursive would hang
    /// here, not fail.)
    @Test func oneAtATimeNeverRunsTwoCompilesTogether() {
        let limit = CompileLimit(oneAtATime: true)
        let inside = OSAllocatedUnfairLock(initialState: (now: 0, most: 0))
        DispatchQueue.concurrentPerform(iterations: 8) { _ in
            limit.run {
                inside.withLock { $0.now += 1; $0.most = max($0.most, $0.now) }
                limit.run { Thread.sleep(forTimeInterval: 0.005) }
                inside.withLock { $0.now -= 1 }
            }
        }
        #expect(inside.withLock { $0.most } == 1)
    }

    /// The first compile stays inside until the second is inside too, which a limit that held
    /// plain runs back would never let happen (it would wait out the 10 s and fail).
    @Test func aPlainRunCompilesSideBySide() {
        let limit = CompileLimit(oneAtATime: false)
        let bothInside = DispatchSemaphore(value: 0)
        let inside = OSAllocatedUnfairLock(initialState: 0)
        let sawBoth = OSAllocatedUnfairLock(initialState: false)
        // A thread each, not `concurrentPerform`: that may run its iterations one after another
        // when its worker threads are busy, and the first would wait for a second not yet started.
        let done = DispatchGroup()
        for _ in 0..<2 {
            done.enter()
            let thread = Thread {
                limit.run {
                    if inside.withLock({ $0 += 1; return $0 }) == 2 {
                        bothInside.signal()
                    } else if bothInside.wait(timeout: .now() + 10) == .success {
                        // Only the first one's word counts: it was still inside when the second came.
                        sawBoth.withLock { $0 = true }
                    }
                }
                done.leave()
            }
            // As high as any thread that may wait for it below: a test's thread waiting on a
            // lower-priority one sets off Xcode's Thread Performance Checker.
            thread.qualityOfService = .userInteractive
            thread.start()
        }
        done.wait()
        #expect(sawBoth.withLock { $0 })
    }
}
