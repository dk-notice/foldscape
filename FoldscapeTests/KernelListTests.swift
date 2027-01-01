import Foundation
import Testing
@testable import Foldscape

/// The learned list of kernels a full test run warms (`KernelList`). A fault here costs no wrong
/// picture, only minutes: the list would silently stop warming, or grow for ever.
@Suite(.tags(.model))
nonisolated struct KernelListTests {
    private static func temporaryFile() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "FoldscapeKernelListTests-\(UUID().uuidString).txt")
    }

    private static func kernel(planes: Int, slice4D: Bool = false) -> KernelList.Kernel {
        KernelList.Kernel(name: "renderSample", key: PipelineKey(planeCount: planes, slice4D: slice4D))
    }

    @Test func aListReadsBackSlowestFirstAndSkipsDamagedLines() throws {
        let file = Self.temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        let quick = Self.kernel(planes: 3), slow = Self.kernel(planes: 6, slice4D: true)

        let written = KernelList(file: file, today: 100)
        written.noteCompile(of: quick, seconds: 1, askedFor: true, today: 100)
        written.noteCompile(of: slow, seconds: 40, askedFor: true, today: 100)
        // Asked for again and answered by macOS's shader cache: the real compile time stays.
        written.noteCompile(of: slow, seconds: 0.01, askedFor: true, today: 100)

        // A line cut short, one written before `PipelineKey` gained an option, and one with a
        // plane count that would crash the compile (it becomes an unsigned function constant).
        let good = try #require(try String(contentsOf: file, encoding: .utf8).split(separator: "\n").first)
        let damaged = #"{"kernel":{"key":{"planeCount":4"#
            + "\n" + #"{"kernel":{"key":{"planeCount":4},"name":"renderSample"},"lastAsked":100,"seconds":9}"#
            + "\n" + good.replacing(/"planeCount":\d+/, with: #""planeCount":-1"#) + "\n"
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(damaged.utf8))
        try handle.close()

        #expect(KernelList(file: file, today: 100).slowestFirst == [slow, quick])
    }

    @Test func aKernelOnlyTheWarmUpCompilesIsDroppedInTime() {
        let file = Self.temporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }
        let stillUsed = Self.kernel(planes: 3), noLongerUsed = Self.kernel(planes: 5)
        let lastDay = 100 + KernelList.keepDays

        let first = KernelList(file: file, today: 100)
        first.noteCompile(of: stillUsed, seconds: 2, askedFor: true, today: 100)
        first.noteCompile(of: noLongerUsed, seconds: 3, askedFor: true, today: 100)

        // Later runs: the warm-up compiles both, a test asks for one. The warm-up's own compile
        // must not count as use, or nothing would ever leave the list.
        let later = KernelList(file: file, today: lastDay)
        #expect(Set(later.slowestFirst) == [stillUsed, noLongerUsed])
        later.noteCompile(of: stillUsed, seconds: 2, askedFor: false, today: lastDay)
        later.noteCompile(of: noLongerUsed, seconds: 3, askedFor: false, today: lastDay)
        later.noteCompile(of: stillUsed, seconds: 0.01, askedFor: true, today: lastDay)
        // A kernel the list doesn't hold is not added by the warm-up either.
        later.noteCompile(of: Self.kernel(planes: 2), seconds: 1, askedFor: false, today: lastDay)

        #expect(KernelList(file: file, today: lastDay + 1).slowestFirst == [stillUsed])
    }
}
