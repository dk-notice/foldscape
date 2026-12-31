import Foundation

/// The kernels a full test run asked for, kept in a file between runs so the next run can compile them
/// side by side before the tests need them (`Renderer.warmListedKernelsOnce`).
///
/// Why: after a shader edit every kernel is new to macOS's shader cache, and a test that renders
/// compiles its kernel on the main thread, where every other test waits. Measured 2026-12-23: 33
/// such compiles, one after another, took 273 s of a 321 s run
/// (`docs/features/rendering.md`, "Warming the tests' kernels").
///
/// The list is learned, not written by hand: each compile is noted here, with how long it took, so
/// the slowest start first. A kernel no test has asked for in `keepDays` is dropped when the list
/// is read. One JSON object per line; a line that doesn't decode (damaged, or written before
/// `PipelineKey` gained an option, or with a plane count Metal can't take) is skipped, and the run
/// that needs that kernel lists it again.
nonisolated final class KernelList: @unchecked Sendable {
    /// One compiled kernel: the shader function and the function constants it was compiled with.
    struct Kernel: Hashable, Codable {
        var name: String
        var key: PipelineKey
    }

    private struct Entry: Codable {
        var kernel: Kernel
        /// How long its last real compile took (one macOS's shader cache didn't answer).
        var seconds: Double
        /// The day a test last asked for it (`KernelList.today`'s count).
        var lastAsked: Int
    }

    /// Days a kernel stays listed after the last test asked for it.
    static let keepDays = 14
    /// A compile shorter than this was answered by macOS's shader cache: it says nothing about
    /// how long the kernel takes, so the stored time stays.
    private static let realCompileSeconds = 0.25

    /// Whole days since the reference date.
    static var today: Int { Int(Date().timeIntervalSinceReferenceDate / 86_400) }

    /// The list of the full test run this process is hosting: a file beside the built app, so
    /// inside the build folder and never in the source folder. Nil in a normal run of the app,
    /// where the binary archive (`PipelineCache`) does this job, and in a run of named suites
    /// (`scripts/test.sh` sets `TEST_RUNNER_WARM_KERNELS`, which reaches the test host as
    /// `WARM_KERNELS`, only when no suite is named): such a run would start dozens of compiles it
    /// doesn't need, and the opt-in sheet and picture suites would fill the list with kernels no
    /// full run asks for. Nil too under Metal shader validation, where kernels compile one at a
    /// time (`CompileLimit`): a warm-up would only put every listed kernel ahead of the one a
    /// test is waiting for, and the instrumented kernels' compile times (many times a plain
    /// compile's) must not replace the list's.
    static let forTestRun: KernelList? = {
        let environment = ProcessInfo.processInfo.environment
        guard environment["XCTestConfigurationFilePath"] != nil, environment["WARM_KERNELS"] != nil,
              !CompileLimit.validatesShaders(environment) else {
            return nil
        }
        return KernelList(file: Bundle.main.bundleURL.deletingLastPathComponent()
            .appending(path: "test-kernels.txt"))
    }()

    private let file: URL
    private let lock = NSLock()
    private var entries: [Kernel: Entry] = [:]

    init(file: URL, today: Int = KernelList.today) {
        self.file = file
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return }
        let decoder = JSONDecoder()
        for line in text.split(separator: "\n") {
            // The plane count becomes an unsigned function constant: a number outside the
            // shader's range would crash the compile, or build a kernel nothing draws with.
            guard let entry = try? decoder.decode(Entry.self, from: Data(line.utf8)),
                  (0...Int(MaxFoldPlanes)).contains(entry.kernel.key.planeCount),
                  today - entry.lastAsked <= Self.keepDays else { continue }
            entries[entry.kernel] = entry
        }
    }

    /// Every listed kernel, the slowest to compile first: with more kernels than lanes, a slow one
    /// started last would finish long after the rest.
    var slowestFirst: [Kernel] {
        lock.withLock {
            entries.values.sorted { $0.seconds > $1.seconds }.map(\.kernel)
        }
    }

    /// Notes one compile. `askedFor`: a test (or the test host's own window) needed the kernel;
    /// false for the warm-up's own compiles, which must not keep a kernel listed by themselves.
    func noteCompile(of kernel: Kernel, seconds: Double, askedFor: Bool, today: Int = KernelList.today) {
        lock.withLock {
            let known = entries[kernel]
            if known == nil && !askedFor { return }
            var entry = known ?? Entry(kernel: kernel, seconds: 0, lastAsked: today)
            if seconds >= Self.realCompileSeconds { entry.seconds = seconds }
            if askedFor { entry.lastAsked = today }
            if let known, known.seconds == entry.seconds, known.lastAsked == entry.lastAsked { return }
            entries[kernel] = entry
            write()
        }
    }

    /// Writes the whole list (a few dozen short lines), replacing the file in one move so a run
    /// stopped half-way never leaves half a file.
    private func write() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let lines = entries.values
            .compactMap { try? encoder.encode($0) }
            .map { String(decoding: $0, as: UTF8.self) }
            .sorted()
        try? Data((lines.joined(separator: "\n") + "\n").utf8).write(to: file, options: .atomic)
    }
}
