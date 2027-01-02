import AppKit
import Darwin
import Foundation
import MetalKit
import Synchronization
import Testing
import simd
@testable import Foldscape

/// A fresh folder in macOS's per-user temp directory, short enough that a socket path inside it
/// stays well under the 103-byte `sun_path` limit.
nonisolated private func makeControlTempDir(prefix: String = "fc-") throws -> URL {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("\(prefix)\(UUID().uuidString.prefix(8))", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

/// POSIX socket safety, timeouts, and `--control` launch argument parsing (`ControlChannel`).
@Suite(.tags(.model))
struct ControlChannelSocketTests {
    /// Connects to a UNIX-domain socket, optionally writes `payload`, and reads the full reply.
    private static func sendRaw(_ payload: [UInt8], to path: String, chunkDelayMs: UInt64 = 0) throws -> String {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        try #require(fd >= 0)
        defer { Darwin.close(fd) }

        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            buffer.copyBytes(from: path.utf8)
            buffer[path.utf8.count] = 0
        }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        try #require(connected == 0)

        if chunkDelayMs > 0 {
            for byte in payload {
                var b = byte
                _ = Darwin.write(fd, &b, 1)
                usleep(useconds_t(chunkDelayMs * 1000))
            }
        } else if !payload.isEmpty {
            payload.withUnsafeBytes { raw in
                _ = Darwin.write(fd, raw.baseAddress, raw.count)
            }
        }

        var response: [UInt8] = []
        var buf = [UInt8](repeating: 0, count: 1024)
        while true {
            let n = read(fd, &buf, buf.count)
            if n <= 0 { break }
            response.append(contentsOf: buf[..<n])
        }
        return String(decoding: response, as: UTF8.self)
    }

    @Test func roundTripCommandAndCleanupRemovesSocket() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("a.sock").path

        let channel = try ControlChannel(path: sock) { line in "echo:\(line)" }
        let reply = try Self.sendRaw(Array("hello world\n".utf8), to: sock)
        #expect(reply == "echo:hello world\n")

        var st = stat()
        #expect(lstat(sock, &st) == 0)
        #expect((st.st_mode & 0o777) == 0o600)

        channel.close()
        #expect(FileManager.default.fileExists(atPath: sock) == false)
    }

    @Test func replacesStaleSocketLeftByEarlierRun() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("stale.sock").path

        // Bind a socket and close it without unlinking to simulate a crashed process.
        let stale = socket(AF_UNIX, SOCK_STREAM, 0)
        try #require(stale >= 0)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            buffer.copyBytes(from: sock.utf8)
            buffer[sock.utf8.count] = 0
        }
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(stale, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        try #require(bound == 0)
        Darwin.close(stale)

        let channel = try ControlChannel(path: sock) { _ in "alive" }
        defer { channel.close() }
        let reply = try Self.sendRaw(Array("ping\n".utf8), to: sock)
        #expect(reply == "alive\n")
    }

    @Test func refusesActiveListenerAtSamePath() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("busy.sock").path

        let first = try ControlChannel(path: sock) { _ in "first" }
        defer { first.close() }

        #expect(throws: ControlError.self) {
            _ = try ControlChannel(path: sock) { _ in "second" }
        }
        // First listener must stay alive and unaffected.
        let reply = try Self.sendRaw(Array("check\n".utf8), to: sock)
        #expect(reply == "first\n")
    }

    @Test func refusesToDeleteRegularFileAtSocketPath() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("notes.txt")
        try Data("important notes".utf8).write(to: file)

        #expect(throws: ControlError.self) {
            _ = try ControlChannel(path: file.path) { _ in "nope" }
        }
        let contents = try String(contentsOf: file, encoding: .utf8)
        #expect(contents == "important notes")
    }

    @Test func inodeCheckPreventsDeletingReplacedFileOnClose() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("inode.sock").path

        let channel = try ControlChannel(path: sock) { _ in "ok" }
        // Simulate another process replacing the path with a new file (different inode).
        unlink(sock)
        let replacement = URL(fileURLWithPath: sock)
        try Data("newer".utf8).write(to: replacement)

        channel.close()
        #expect(FileManager.default.fileExists(atPath: sock))
        #expect(try String(contentsOf: replacement, encoding: .utf8) == "newer")
    }

    @Test func rejectsLineExceedingMaxLengthWithoutRunningHandler() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("long.sock").path

        let called = Mutex(false)
        let channel = try ControlChannel(path: sock) { _ in
            called.withLock { $0 = true }
            return "ran"
        }
        defer { channel.close() }

        let oversized = Array(repeating: UInt8(ascii: "a"), count: ControlChannel.maxLineLength + 1)
            + [UInt8(ascii: "\n")]
        let reply = try Self.sendRaw(oversized, to: sock)
        #expect(reply.hasPrefix("error:"))
        #expect(called.withLock { $0 } == false)
    }

    @Test func rejectsUnfinishedLineAfterDeadlineWithoutRunningHandler() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("timeout.sock").path

        let called = Mutex(false)
        let channel = try ControlChannel(path: sock, timeout: .milliseconds(150)) { _ in
            called.withLock { $0 = true }
            return "ran"
        }
        defer { channel.close() }

        // Send partial line with no trailing newline and wait for server deadline.
        let reply = try Self.sendRaw(Array("help".utf8), to: sock)
        #expect(reply.hasPrefix("error:"))
        #expect(called.withLock { $0 } == false)
    }

    @Test func rejectsTricklingBytesExceedingWholeLineDeadline() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("trickle.sock").path

        let called = Mutex(false)
        let channel = try ControlChannel(path: sock, timeout: .milliseconds(180)) { _ in
            called.withLock { $0 = true }
            return "ran"
        }
        defer { channel.close() }

        // 6 bytes × 50 ms = 300 ms > 180 ms whole-line deadline.
        let reply = try Self.sendRaw(Array("state\n".utf8), to: sock, chunkDelayMs: 50)
        #expect(reply.hasPrefix("error:"))
        #expect(called.withLock { $0 } == false)
    }

    @Test func launchSocketPathParsesControlFlagVariants() {
        #expect(ControlChannel.launchSocketPath(arguments: ["Foldscape"]) == nil)
        #expect(ControlChannel.launchSocketPath(arguments: ["Foldscape", "--control"]) == ControlChannel.defaultPath)
        #expect(ControlChannel.launchSocketPath(arguments: ["Foldscape", "--control", "/tmp/a.sock"]) == "/tmp/a.sock")
        #expect(ControlChannel.launchSocketPath(arguments: ["Foldscape", "--control=/tmp/b.sock"]) == "/tmp/b.sock")
        #expect(ControlChannel.launchSocketPath(arguments: ["Foldscape", "--control", "-NSDocumentRevisionsDebugMode", "YES"])
                == ControlChannel.defaultPath)
    }

    @Test func closeReleasesChannelWithoutRetainCycle() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("dealloc.sock").path

        weak var weakChannel: ControlChannel?
        do {
            let channel = try ControlChannel(path: sock) { _ in "ok" }
            weakChannel = channel
            #expect(try Self.sendRaw(Array("ping\n".utf8), to: sock) == "ok\n")
            channel.close()
        }
        #expect(weakChannel == nil)
        #expect(FileManager.default.fileExists(atPath: sock) == false)
    }

    @Test func stalledClientDoesNotBlockConcurrentFastCommand() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("concurrent.sock").path

        let channel = try ControlChannel(path: sock, timeout: .seconds(2)) { line in "reply:\(line)" }
        defer { channel.close() }

        // Client 1 connects and stalls without sending a newline.
        let stalledFD = socket(AF_UNIX, SOCK_STREAM, 0)
        try #require(stalledFD >= 0)
        defer { Darwin.close(stalledFD) }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            buffer.copyBytes(from: sock.utf8)
            buffer[sock.utf8.count] = 0
        }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(stalledFD, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        try #require(connected == 0)

        // Client 2 must get its reply immediately without waiting for client 1's 2 s timeout.
        let start = ContinuousClock.now
        let fastReply = try Self.sendRaw(Array("fast\n".utf8), to: sock)
        let elapsed = ContinuousClock.now - start
        #expect(fastReply == "reply:fast\n")
        #expect(elapsed < .seconds(1))
    }

    @Test func capsConcurrentConnectionsAndRecoversOnceSlotFrees() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("cap.sock").path

        let channel = try ControlChannel(
            path: sock,
            timeout: .milliseconds(400),
            maxConcurrentConnections: 2
        ) { line in "ok:\(line)" }
        defer { channel.close() }

        func connectStalled() throws -> Int32 {
            let fd = socket(AF_UNIX, SOCK_STREAM, 0)
            try #require(fd >= 0)
            var address = sockaddr_un()
            address.sun_family = sa_family_t(AF_UNIX)
            withUnsafeMutableBytes(of: &address.sun_path) { buffer in
                buffer.copyBytes(from: sock.utf8)
                buffer[sock.utf8.count] = 0
            }
            let connected = withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
                }
            }
            try #require(connected == 0)
            return fd
        }

        func drainToEOF(_ fd: Int32) {
            var buf = [UInt8](repeating: 0, count: 256)
            while read(fd, &buf, buf.count) > 0 {}
        }

        func waitUntil(deadline: Duration = .seconds(5), _ condition: () -> Bool) -> Bool {
            let limit = ContinuousClock.now + deadline
            while ContinuousClock.now < limit {
                if condition() { return true }
                usleep(5_000)
            }
            return condition()
        }

        // Fill both slots with stalled clients and wait until both are registered on the server.
        let stalled1 = try connectStalled()
        let stalled2 = try connectStalled()
        defer {
            Darwin.close(stalled1)
            Darwin.close(stalled2)
        }
        #expect(waitUntil { channel.activeConnectionCount == 2 })

        // Third concurrent client is rejected immediately with an error rather than piling up.
        let rejected = try Self.sendRaw(Array("third\n".utf8), to: sock)
        #expect(rejected.hasPrefix("error:"))
        #expect(rejected.contains("too many concurrent connections"))

        // Drain both stalled clients to EOF and wait until the server releases their slots.
        drainToEOF(stalled1)
        drainToEOF(stalled2)
        #expect(waitUntil { channel.activeConnectionCount == 0 })

        let recovered = try Self.sendRaw(Array("after\n".utf8), to: sock)
        #expect(recovered == "ok:after\n")
    }

    @Test func onReplyWrittenFiresAfterClientReceivesFullReply() throws {
        let dir = try makeControlTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let sock = dir.appendingPathComponent("quit-hook.sock").path

        let semaphore = DispatchSemaphore(value: 0)
        let receivedLine = Mutex<String?>(nil)
        let channel = try ControlChannel(
            path: sock,
            onReplyWritten: { line in
                receivedLine.withLock { $0 = line }
                semaphore.signal()
            }
        ) { _ in "ok" }
        defer { channel.close() }

        let reply = try Self.sendRaw(Array("quit\n".utf8), to: sock)
        #expect(reply == "ok\n")
        #expect(semaphore.wait(timeout: .now() + .seconds(5)) == .success)
        #expect(receivedLine.withLock { $0 } == "quit")
    }
}

/// Command-line grammar parsing (`ControlCommand`).
@Suite(.tags(.model))
nonisolated struct ControlCommandTests {
    @Test func parsesEveryValidCommandShape() throws {
        #expect(try ControlCommand.parse("help").get() == .help)
        #expect(try ControlCommand.parse("state").get() == .state)
        #expect(try ControlCommand.parse("window-id").get() == .windowID(.main))
        #expect(try ControlCommand.parse("window-id sheet").get() == .windowID(.sheet))
        #expect(try ControlCommand.parse("window-size").get() == .windowSize(width: nil, height: nil))
        #expect(try ControlCommand.parse("window-size 1280 800").get() == .windowSize(width: 1280, height: 800))
        #expect(try ControlCommand.parse("wait-samples").get() == .waitSamples(count: nil, timeoutSeconds: 60))
        #expect(try ControlCommand.parse("wait-samples 64").get() == .waitSamples(count: 64, timeoutSeconds: 60))
        #expect(try ControlCommand.parse("wait-samples 32 15").get() == .waitSamples(count: 32, timeoutSeconds: 15))
        #expect(try ControlCommand.parse("capture /tmp/my shot.png").get() == .capture(path: "/tmp/my shot.png"))
        #expect(try ControlCommand.parse("capture \"/tmp/quoted shot.png\"").get() == .capture(path: "/tmp/quoted shot.png"))
        #expect(try ControlCommand.parse("render /tmp/House of Windows.png 1680 2100 512").get()
                == .render(path: "/tmp/House of Windows.png", width: 1680, height: 2100, samples: 512, adaptive: true))
        #expect(try ControlCommand.parse("render \"/tmp/House of Windows.png\" 16 16384 1 adaptive").get()
                == .render(path: "/tmp/House of Windows.png", width: 16, height: 16384, samples: 1, adaptive: true))
        #expect(try ControlCommand.parse("render /tmp/My 2026 Shot.png 640 800 2048 uniform").get()
                == .render(path: "/tmp/My 2026 Shot.png", width: 640, height: 800, samples: 2048, adaptive: false))
        #expect(try ControlCommand.parse("quit").get() == .quit)
        #expect(try ControlCommand.parse("presets").get() == .presets)
        #expect(try ControlCommand.parse("preset Gossamer Cage").get() == .preset(name: "Gossamer Cage"))
        #expect(try ControlCommand.parse("preset \"Gossamer Cage\"").get() == .preset(name: "Gossamer Cage"))
        #expect(try ControlCommand.parse("open /tmp/a b.foldscape").get() == .open(path: "/tmp/a b.foldscape"))
        #expect(try ControlCommand.parse("save /tmp/out.foldscape").get() == .save(path: "/tmp/out.foldscape"))
        #expect(try ControlCommand.parse("camera").get() == .getCamera)
        #expect(try ControlCommand.parse("camera 30 -15 4.5").get()
                == .setCamera(yaw: 30, pitch: -15, distance: 4.5, target: nil))
        #expect(try ControlCommand.parse("camera 30 -15 4.5 1 2 -3").get()
                == .setCamera(yaw: 30, pitch: -15, distance: 4.5, target: SIMD3(1, 2, -3)))
        #expect(try ControlCommand.parse("reset-camera").get() == .resetCamera)
        #expect(try ControlCommand.parse("frame").get() == .frame)
        #expect(try ControlCommand.parse("get-out").get() == .getOut)
        #expect(try ControlCommand.parse("probe-center").get() == .probeCenter)
        #expect(try ControlCommand.parse(#"patch {"post": {"exposure": 1}}"#).get()
                == .patch(json: #"{"post": {"exposure": 1}}"#))
        #expect(try ControlCommand.parse("mutate shape").get() == .mutate(scope: .shape, strength: nil))
        #expect(try ControlCommand.parse("mutate light wild").get() == .mutate(scope: .light, strength: .wild))
        #expect(try ControlCommand.parse("variations open").get() == .openVariations(scope: nil))
        #expect(try ControlCommand.parse("variations open surface").get() == .openVariations(scope: .surface))
        #expect(try ControlCommand.parse("variations close").get() == .closeVariations)
        #expect(try ControlCommand.parse("pin").get() == .pin)
        #expect(try ControlCommand.parse("undo").get() == .undo)
        #expect(try ControlCommand.parse("redo").get() == .redo)
        #expect(try ControlCommand.parse("mode edit").get() == .mode(.edit))
        #expect(try ControlCommand.parse("appearance system").get() == .appearance(.system))
        #expect(try ControlCommand.parse("tab camera").get() == .tab(.camera))
        #expect(try ControlCommand.parse("inspector-width 300").get() == .inspectorWidth(300))
        #expect(try ControlCommand.parse("tab world").get() == .tab(.world))
        #expect(try ControlCommand.parse("tab post").get() == .tab(.post))
        #expect(try ControlCommand.parse("inspector off").get() == .inspector(false))
        #expect(try ControlCommand.parse("browser on forms").get() == .browser(true, tab: .forms))
        #expect(try ControlCommand.parse("browser on symmetries").get() == .browser(true, tab: .forms))
        #expect(try ControlCommand.parse("browser on vary").get() == .browser(true, tab: .vary))
        #expect(try ControlCommand.parse("pins on").get() == .pins(true))
        #expect(try ControlCommand.parse("pins off").get() == .pins(false))
        #expect(try ControlCommand.parse("mixer on 0.5").get() == .mixer(true, amount: 0.5))
        #expect(try ControlCommand.parse("mixer-tracks off").get() == .mixerTracks(false, weights: [:]))
        #expect(try ControlCommand.parse("mixer-tracks on shape=0 sky=0.5").get()
                == .mixerTracks(true, weights: [.shape: 0, .sky: 0.5]))
        #expect(try ControlCommand.parse("timeline on").get() == .timeline(true))
        #expect(try ControlCommand.parse("mixer-b Shakudo Carapace").get() == .mixerB(presetName: "Shakudo Carapace"))
        #expect(try ControlCommand.parse("shuffle-b").get() == .shuffleB)
        #expect(try ControlCommand.parse("key add").get() == .addKey)
        #expect(try ControlCommand.parse("key duplicate").get() == .duplicateKey)
        #expect(try ControlCommand.parse("quick-loop turntable").get() == .quickLoop(.turntable360))
        #expect(try ControlCommand.parse("quick-loop unfold4d").get() == .quickLoop(.unfold4D))
        #expect(try ControlCommand.parse("quick-loop colorflow").get() == .quickLoop(.colorFlow))
        #expect(try ControlCommand.parse("quick-loop pingpong").get() == .quickLoop(.mixerPingPong))
        #expect(try ControlCommand.parse("close-loop").get() == .closeLoop)
        #expect(try ControlCommand.parse("stretch-keys").get() == .stretchKeys)
        #expect(try ControlCommand.parse("time 2.5").get() == .time(2.5))
        #expect(try ControlCommand.parse("auto-key off").get() == .autoKey(false))
        #expect(try ControlCommand.parse("custom-camera on").get() == .customCamera(true))
        #expect(try ControlCommand.parse("empty-lanes on").get() == .emptyLanes(true))
        #expect(try ControlCommand.parse("lanes off").get() == .lanes(false))
        #expect(try ControlCommand.parse("move fractal").get() == .move(.fractal))
        #expect(try ControlCommand.parse("quality on").get() == .quality(true))
        #expect(try ControlCommand.parse("shortcuts on").get() == .shortcuts(true))
        #expect(try ControlCommand.parse("clean-canvas on").get() == .cleanCanvas(true))
        #expect(try ControlCommand.parse("history on").get() == .history(true))
        #expect(try ControlCommand.parse("history-jump 2").get() == .historyJump(2))
        #expect(try ControlCommand.parse("preview-res full").get() == .previewResolution(.full))
        #expect(try ControlCommand.parse("preview-res 360p").get() == .previewResolution(.p360))
        #expect(try ControlCommand.parse("fps-floor 120").get() == .fpsFloor(.fps120))
        #expect(try ControlCommand.parse("view normals").get() == .view(.normals))
        #expect(try ControlCommand.parse("samples 128").get() == .samples(128))
        #expect(try ControlCommand.parse("denoise off").get() == .denoise(false))
        #expect(try ControlCommand.parse("hdr off").get() == .hdr(false))
    }

    @Test(arguments: [
        "",
        "   ",
        "bogus",
        "help extra",
        "window-id bogus",
        "window-size 100 100",
        "inspector-width 279", "inspector-width 421", "inspector-width wide",
        "wait-samples 0",
        "wait-samples 32 0",
        "capture",
        "render",
        "render /tmp/out.png 640 800",
        "render /tmp/out.png 15 800 32",
        "render /tmp/out.png 640 16385 32",
        "render /tmp/out.png 640 800 0",
        "render /tmp/out.png 640 800 2049",
        "render /tmp/out.png 640 800 32 fast",
        "render /tmp/out.png 640 800 32 adaptive uniform",
        "render 640 800 32",
        "render \"\" 640 800 32",
        "preset",
        "camera 10 20",
        "camera 0 95 5",
        "camera 0 10 0",
        "camera nan 10 5",
        "mutate bogus",
        "mutate shape extreme",
        "variations close shape",
        "mode bogus",
        "appearance light",
        "tab bogus",
        "inspector maybe",
        "browser on bogus",
        "browser on pins",
        "pins maybe",
        "mixer on 1.5",
        "mixer-tracks",
        "mixer-tracks maybe",
        "mixer-tracks on shape=1.5",
        "mixer-tracks on shape",
        "mixer-tracks on camera=0.5",
        "mixer-tracks on shape=0.2 shape=0.4",
        "timeline maybe",
        "key delete",
        "quick-loop bogus",
        "close-loop extra",
        "stretch-keys extra",
        "time -1",
        "time nan",
        "auto-key maybe",
        "custom-camera maybe",
        "empty-lanes maybe",
        "probe-center now",
        "patch",
        "move bogus",
        "quality maybe",
        "clean-canvas maybe",
        "history maybe",
        "history-jump -1",
        "preview-res 1080p",
        "fps-floor 45",
        "view focus-probe",
        "samples 0",
        "samples 1",
        "samples 50",
        "samples 2048",
        "samples 99999",
        "denoise yes",
        "hdr 1",
    ])
    func rejectsMalformedCommands(line: String) {
        if case .success(let cmd) = ControlCommand.parse(line) {
            Issue.record("Expected failure for '\(line)', parsed \(cmd)")
        }
    }
}

/// Dispatching control commands onto `AppState` drives the same actions and undo history as the UI.
@MainActor
struct ControlDispatchTests {
    private static func makeStateWithPresets() throws -> (AppState, URL) {
        let dir = try makeControlTempDir(prefix: "fc-state-")
        let library = PresetLibrary(builtInFolder: dir, userFolder: dir.appendingPathComponent("user"))
        var alt = SceneModel()
        alt.fractal.iterations = 12
        alt.fractal.scale = 2.4
        try SceneFile.data(for: SceneFile.Contents(scene: alt)).write(
            to: dir.appendingPathComponent("Sample Specimen.preset.json")
        )
        let state = AppState.forTests(presetLibrary: library)
        state.undoManager = UndoManager.groupedByHand()
        return (state, dir)
    }

    @Test(.tags(.model)) func uiAndViewingCommandsUpdateAppStateAndStateSummary() async {
        let state = AppState.forTests()
        #expect(await state.respondToControl("mode animate") == "ok mode animate")
        #expect(state.workspace.workspaceMode == .animate && state.workspace.showsInspector && state.workspace.showsTimeline && state.workspace.showsMixer == false && state.workspace.showsStudioBrowser == false)

        #expect(await state.respondToControl("appearance system") == "ok appearance system")
        #expect(state.workspace.windowAppearance == .system)

        #expect(await state.respondToControl("timeline off") == "ok timeline off")
        #expect(state.workspace.showsTimeline == false)

        #expect(await state.respondToControl("quality on") == "ok quality on")
        #expect(state.workspace.showsViewportQuality)

        #expect(await state.respondToControl("inspector off") == "ok inspector off")
        #expect(state.workspace.showsInspector == false)

        #expect(await state.respondToControl("inspector off") == "ok inspector off")
        #expect(await state.respondToControl("inspector-width 300") == "ok inspector-width 300")
        #expect(state.workspace.inspectorWidth == 300 && state.workspace.showsInspector)

        // Step 70a: the Color tab's word, and the old Shape tab's, which answers as Fractal.
        #expect(await state.respondToControl("tab color") == "ok tab color")
        #expect(state.workspace.inspectorTab == .colour)
        #expect(await state.respondToControl("tab shape") == "ok tab fractal")
        #expect(state.workspace.inspectorTab == .fractal)
        #expect(await state.respondToControl("tab light") == "ok tab light")
        #expect(state.workspace.inspectorTab == .light && state.workspace.showsInspector)

        #expect(await state.respondToControl("browser on symmetries") == "ok browser on forms")
        #expect(state.workspace.showsStudioBrowser && state.workspace.studioBrowserTab == .forms)

        #expect(await state.respondToControl("pins on") == "ok pins on")
        #expect(state.workspace.showsPinsStrip)
        #expect(await state.respondToControl("pins off") == "ok pins off")
        #expect(state.workspace.showsPinsStrip == false)

        #expect(await state.respondToControl("browser on forms") == "ok browser on forms")
        #expect(state.workspace.showsStudioBrowser && state.workspace.studioBrowserTab == .forms)

        #expect(await state.respondToControl("view depth") == "ok view depth")
        #expect(state.viewport.debugView == .depth)

        #expect(await state.respondToControl("samples 64") == "ok samples 64")
        #expect(state.viewport.sampleTarget == 64)

        #expect(await state.respondToControl("denoise off") == "ok denoise off")
        #expect(state.viewport.denoise == false)

        #expect(await state.respondToControl("hdr off") == "ok hdr off")
        #expect(state.viewport.hdr == false)

        #expect(await state.respondToControl("move light") == "ok move light")
        #expect(state.viewport.moveTarget == .light)

        #expect(await state.respondToControl("shortcuts on") == "ok shortcuts on")
        #expect(state.workspace.showsShortcuts)

        #expect(await state.respondToControl("clean-canvas on") == "ok clean-canvas on")
        #expect(state.workspace.isCleanCanvas)
        #expect(await state.respondToControl("clean-canvas off") == "ok clean-canvas off")
        #expect(state.workspace.isCleanCanvas == false)

        #expect(await state.respondToControl("history on") == "ok history on")
        #expect(state.workspace.showsUndoHistory)

        #expect(await state.respondToControl("preview-res full") == "ok preview-res full")
        #expect(state.viewport.previewResolution == .full)
        #expect(await state.respondToControl("preview-res 360p") == "ok preview-res 360p")
        #expect(state.viewport.previewResolution == .p360)

        #expect(await state.respondToControl("fps-floor 30") == "ok fps-floor 30")
        #expect(state.viewport.previewFrameRateFloor == .fps30)

        #expect(await state.respondToControl("lanes off") == "ok lanes off")
        #expect(state.timelineView.showsLanes == false)

        #expect(await state.respondToControl("empty-lanes on") == "ok empty-lanes on")
        #expect(state.timelineView.showsEmptyLanes)

        #expect(await state.respondToControl("auto-key off") == "ok auto-key off")
        #expect(state.autoKey == false)

        #expect(await state.respondToControl("custom-camera on") == "ok custom-camera on")
        #expect(state.usesCustomCamera)

        #expect(await state.respondToControl("quick-loop turntable") == "ok quick-loop turntable360 (keys=2)")
        #expect(state.timeline.track(.camera).keys.count == 2)
        #expect(state.usesCustomCamera == false)

        #expect(await state.respondToControl("key duplicate") == "ok duplicate at 1.00s (keys=3)")
        #expect(state.timeline.track(.camera).keys.count == 3)

        #expect(await state.respondToControl("time 2.5") == "ok time 2.50s")
        #expect(state.currentTime == 2.5)

        // Exercise close-loop and stretch-keys dispatch on a partial span.
        state.clear(.allKeys)
        state.currentTime = 2
        _ = await state.respondToControl("key add")
        state.currentTime = 6
        var fractal = state.scene.fractal
        fractal.scale = 2.4
        state.set(\.fractal, to: fractal, actionName: "Scale")
        state.autoKey = true
        state.set(\.fractal, to: fractal, actionName: "Scale")
        #expect(await state.respondToControl("stretch-keys") == "ok stretch-keys (keys=2)")
        #expect(await state.respondToControl("close-loop") == "ok close-loop (keys=2)")
        #expect(await state.respondToControl("auto-key off") == "ok auto-key off")
        #expect(await state.respondToControl("time 2.5") == "ok time 2.50s")

        let summary = await state.respondToControl("state")
        #expect(summary.contains("mode=animate"))
        #expect(summary.contains("appearance=system"))
        #expect(summary.contains("timeline=off"))
        #expect(summary.contains("quality=on"))
        #expect(summary.contains("tab=light"))
        #expect(summary.contains("browser=on"))
        #expect(summary.contains("browser-tab=forms"))
        #expect(summary.contains("pins-strip=off"))
        #expect(summary.contains("view=depth"))
        #expect(summary.contains("samples=0/1"))
        #expect(summary.contains("sample-target=64"))
        #expect(summary.contains("denoise=off"))
        #expect(summary.contains("hdr=off"))
        #expect(summary.contains("move=light"))
        #expect(summary.contains("shortcuts=on"))
        #expect(summary.contains("clean-canvas=off"))
        #expect(summary.contains("history=on"))
        #expect(summary.contains("history-index="))
        #expect(summary.contains("preview-res=360p"))
        #expect(summary.contains("fps-floor=30"))
        #expect(summary.contains("lanes=off"))
        #expect(summary.contains("empty-lanes=on"))
        #expect(summary.contains("auto-key=off"))
        #expect(summary.contains("custom-camera=off"))
        #expect(summary.contains("time=2.50"))
    }

    @Test(.tags(.model)) func presetMixerKeyPinMutateAndUndoRoundTrip() async throws {
        let (state, dir) = try Self.makeStateWithPresets()
        defer { try? FileManager.default.removeItem(at: dir) }

        let list = await state.respondToControl("presets")
        #expect(list.contains("Sample Specimen"))

        #expect(await state.respondToControl("preset sample specimen") == "ok Sample Specimen")
        #expect(state.scene.fractal.iterations == 12)

        let beforeMutate = state.scene.material
        #expect(await state.respondToControl("mutate surface wild") == "ok mutate surface wild")
        #expect(state.scene.material != beforeMutate)

        let undoReply = await state.respondToControl("undo")
        #expect(undoReply.hasPrefix("ok undo"))
        #expect(state.scene.material == beforeMutate)

        let redoReply = await state.respondToControl("redo")
        #expect(redoReply.hasPrefix("ok redo"))
        #expect(state.scene.material != beforeMutate)

        // Jump straight back to Initial Scene via history-jump, then reject out-of-range index.
        #expect(await state.respondToControl("history-jump 0") == "ok history-jump 0 Initial Scene")
        #expect(state.scene.fractal.iterations == Fractal().iterations)
        #expect(await state.respondToControl("history-jump 2") == "ok history-jump 2 Mutate Surface")
        #expect(state.scene.material != beforeMutate)
        #expect((await state.respondToControl("history-jump 99")).hasPrefix("error:"))

        // With B empty the Tracks tiles are off in the window, so a weight is refused whole.
        #expect((await state.respondToControl("mixer-tracks on shape=0")).hasPrefix("error:"))
        #expect(state.mixer.weights.areFull && !state.workspace.showsMixerWeights)

        #expect(await state.respondToControl("mixer-b Sample Specimen") == "ok mixer-b Sample Specimen")
        #expect(state.mixer.b?.name == "Sample Specimen")

        #expect(await state.respondToControl("mixer on 0.4") == "ok mixer on mix=0.40")
        #expect(state.workspace.showsMixer && abs(state.mixer.amount - 0.4) < 1e-6)

        // The Tracks line: shown, and two weights set as one undo step that Undo takes back.
        #expect(await state.respondToControl("mixer-tracks on shape=0 sky=0.5")
                == "ok mixer-tracks on shape=0.00 surface=1.00 lights=1.00 sky=0.50")
        #expect(state.workspace.showsMixerWeights)
        #expect(state.mixer.weights.shape == 0 && state.mixer.weights.sky == 0.5)
        #expect((await state.respondToControl("state")).contains("mixer-tracks=on mixer-weights=shape=0.00,surface=1.00,lights=1.00,sky=0.50"))
        #expect(await state.respondToControl("undo") == "ok undo Change Mixer Weights")
        #expect(state.mixer.weights.areFull && abs(state.mixer.amount - 0.4) < 1e-6)
        #expect(await state.respondToControl("mixer-tracks off")
                == "ok mixer-tracks off shape=1.00 surface=1.00 lights=1.00 sky=1.00")
        #expect(!state.workspace.showsMixerWeights)

        let pinReply = await state.respondToControl("pin")
        #expect(pinReply.contains("pins=1"))
        #expect(state.studio.snapshots.count == 1)

        let keyReply = await state.respondToControl("key add")
        #expect(keyReply.contains("keys=1"))
        #expect(state.timeline.isEmpty == false)

        #expect(await state.respondToControl("variations open light") == "ok variations open light")
        #expect(state.workspace.showsStudioBrowser && state.workspace.studioBrowserTab == .vary && state.workspace.showsVariations && state.studio.variationsScope == .light)
        #expect(await state.respondToControl("variations close") == "ok variations close")
        #expect(state.workspace.showsVariations == false)
    }

    @Test(.tags(.model)) func cameraSetResetAndFramingProbesWork() async {
        let state = AppState.forTests()
        let setReply = await state.respondToControl("camera 45 -20 3.5 1 2 3")
        #expect(setReply.hasPrefix("ok yaw=45.0 pitch=-20.0 dist=3.5 target=1.0,2.0,3.0 fov="))
        #expect(state.scene.camera.target == SIMD3(1, 2, 3))

        let resetReply = await state.respondToControl("reset-camera")
        #expect(resetReply.hasPrefix("ok "))
        #expect(state.scene.camera == OrbitCamera())

        var framed = OrbitCamera()
        framed.distance = 8.25
        state.measureFraming = { _, _ in framed }
        let frameReply = await state.respondToControl("frame")
        #expect(frameReply.contains("dist=8.25 "))
        #expect(state.scene.camera.distance == 8.25)

        state.measureGetOut = { _ in nil }
        let getOutReply = await state.respondToControl("get-out")
        #expect(getOutReply.hasPrefix("error:"))
    }

    /// `patch` is an edit like the inspector's: one undo step, the camera where it was, and a
    /// patch that can't apply changes nothing.
    @Test(.tags(.model)) func patchIsOneUndoStepAndLeavesTheCamera() async throws {
        let (state, dir) = try Self.makeStateWithPresets()
        defer { try? FileManager.default.removeItem(at: dir) }
        _ = await state.respondToControl("camera 45 -20 3.5")
        let before = state.scene

        let reply = await state.respondToControl(#"patch {"material":{"roughness":0.25},"lens":{"aperture":0.02}}"#)
        #expect(reply == "ok patch")
        var expected = before
        expected.material.roughness = 0.25
        expected.lens.aperture = 0.02
        #expect(state.scene == expected)

        #expect(await state.respondToControl(#"patch {"material":{"roughness":0.25}}"#) == "ok patch (no change)")
        #expect(await state.respondToControl(#"patch {"material":{"ruffness":0.5}}"#)
                == "error: unknown key 'material.ruffness'")
        #expect(state.scene == expected)

        #expect(await state.respondToControl("undo") == "ok undo Patch Scene")
        #expect(state.scene == before)
        #expect(await state.respondToControl("undo").hasPrefix("ok undo Patch") == false)
    }

    @Test(.tags(.model)) func probeCenterSaysWhatTheMiddleOfThePictureMeets() async {
        let state = AppState.forTests()
        #expect(await state.respondToControl("probe-center") == "error: renderer center probe is not ready")
        // Before the viewport has drawn it has no real size: the probe still asks for a real picture's
        // detail, not a 1-pixel one's (which stops the ray far short of the surface).
        var askedDetail = 0
        state.measureCenter = { _, detailHeight in
            askedDetail = detailHeight
            return .sky
        }
        _ = await state.respondToControl("probe-center")
        #expect(askedDetail >= 360)
        state.measureCenter = { _, _ in .surface(distance: 2.31416) }
        #expect(await state.respondToControl("probe-center") == "ok hit=true distance=2.31416 inside=false")
        state.measureCenter = { _, _ in .sky }
        #expect(await state.respondToControl("probe-center") == "ok hit=false inside=false")
        state.measureCenter = { _, _ in .inside }
        #expect(await state.respondToControl("probe-center") == "ok hit=false inside=true")
        state.measureCenter = { _, _ in nil }
        #expect(await state.respondToControl("probe-center").hasPrefix("error:"))
    }

    /// A deep zoom's camera is a few hundred-thousandths from its target, and a reply is how an
    /// agent keeps a shot: the numbers `camera` prints, sent back, must give the same camera
    /// (three decimals once read `dist=0.000`, which the command refuses).
    @Test(.tags(.model)) func aDeepZoomsCameraReadsBackFromItsReply() async throws {
        let state = AppState.forTests()
        _ = await state.respondToControl("camera 33.123456789 -12.987654321 0.000145 0.123451 -0.123456 1.000004")
        let deep = state.scene.camera
        #expect(deep.distance == 0.000145)

        let reply = await state.respondToControl("camera")
        var values: [String: String] = [:]
        for word in reply.split(separator: " ") {
            let pair = word.split(separator: "=", maxSplits: 1)
            if pair.count == 2 { values[String(pair[0])] = String(pair[1]) }
        }
        let yaw = try #require(values["yaw"]), pitch = try #require(values["pitch"])
        let dist = try #require(values["dist"]), target = try #require(values["target"])
        // The whole-scene snapshot carries the same text.
        #expect(await state.respondToControl("state").hasSuffix(reply))

        _ = await state.respondToControl("reset-camera")
        let setReply = await state.respondToControl(
            "camera \(yaw) \(pitch) \(dist) \(target.replacingOccurrences(of: ",", with: " "))")
        #expect(setReply == "ok \(reply)")
        #expect(state.scene.camera == deep)

        // Two deep distances, and two targets apart in the fifth decimal, read differently.
        _ = await state.respondToControl("camera 33 -12 0.000027 0.123459 -0.123456 1.000004")
        let deeper = await state.respondToControl("camera")
        #expect(deeper.contains("dist=2.7e-05 "))
        #expect(deeper.contains("target=0.123459,") && reply.contains("target=0.123451,"))
    }

    /// A surface a deep zoom's camera nearly touches doesn't read as distance 0.
    @Test(.tags(.model)) func probeCenterKeepsAVerySmallDistance() async {
        let state = AppState.forTests()
        state.measureCenter = { _, _ in .surface(distance: 0.000027) }
        #expect(await state.respondToControl("probe-center") == "ok hit=true distance=2.7e-05 inside=false")
        state.measureCenter = { _, _ in .surface(distance: 0.000145) }
        #expect(await state.respondToControl("probe-center") == "ok hit=true distance=0.000145 inside=false")
        // The GPU's single precision, widened: its noise digits aren't printed.
        state.measureCenter = { _, _ in .surface(distance: Double(Float(2.31416))) }
        #expect(await state.respondToControl("probe-center") == "ok hit=true distance=2.31416 inside=false")
    }

    @Test(.tags(.model)) func saveAndOpenRoundTripOverControl() async throws {
        let dir = try makeControlTempDir(prefix: "fc-io-")
        defer { try? FileManager.default.removeItem(at: dir) }

        let state = AppState.forTests()
        state.set(\.fractal.iterations, to: 14, actionName: "Change Iterations")
        let file = dir.appendingPathComponent("saved.foldscape")
        let saveReply = await state.respondToControl("save \(file.path)")
        #expect(saveReply == "ok \(file.path)")
        #expect(state.hasUnsavedChanges == false)

        state.set(\.fractal.iterations, to: 5, actionName: "Change Iterations")
        #expect(state.scene.fractal.iterations == 5)

        let openReply = await state.respondToControl("open \(file.path)")
        #expect(openReply == "ok \(file.path)")
        #expect(state.scene.fractal.iterations == 14)
        #expect(state.hasUnsavedChanges == false)
    }

    @Test(.tags(.model)) func quitAndEmptyUndoReturnExpectedReplies() async {
        let state = AppState.forTests()
        state.undoManager = UndoManager.groupedByHand()
        #expect(await state.respondToControl("undo") == "error: nothing to undo")
        #expect(await state.respondToControl("redo") == "error: nothing to redo")

        var quitRequested = false
        state.requestControlQuit = { quitRequested = true }
        #expect(await state.respondToControl("quit") == "ok")
        #expect(quitRequested)
    }

    @Test(.tags(.model)) func windowIDAndWindowSizeWorkOnAttachedWindow() async {
        let state = AppState.forTests()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 600),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        state.mainWindow = window

        let idReply = await state.respondToControl("window-id")
        #expect(idReply == "\(window.windowNumber)")
        #expect(await state.respondToControl("window-id sheet") == "error: no sheet is open")

        let setReply = await state.respondToControl("window-size 1024 768")
        #expect(setReply == "ok 1024x768")
        #expect(await state.respondToControl("window-size") == "1024x768")
        #expect(state.workspace.isCompactWindow)

        let wideReply = await state.respondToControl("window-size 1440 930")
        #expect(wideReply == "ok 1440x930")
        #expect(state.workspace.isCompactWindow == false)
    }

    @Test(.tags(.model)) func mutateShapeAwaitsAsyncProbeAndErrorsWhenProbeReturnsNil() async {
        let state = AppState.forTests()
        state.resolveMutation = { scope, base, _, _, _, _ in
            #expect(scope == .shape)
            var mutated = base
            mutated.fractal.scale = base.fractal.scale + 0.25
            return mutated
        }
        let okReply = await state.respondToControl("mutate shape gentle")
        #expect(okReply == "ok mutate shape gentle")
        #expect(abs(state.scene.fractal.scale - (SceneModel().fractal.scale + 0.25)) < 1e-6)

        state.resolveMutation = { scope, _, _, _, _, _ in
            #expect(scope == .shape)
            return nil
        }
        let failReply = await state.respondToControl("mutate shape wild")
        #expect(failReply.hasPrefix("error:"))
    }

    @Test(.tags(.model)) func shuffleBWaitSamplesAndCaptureDispatchWork() async throws {
        let (state, dir) = try Self.makeStateWithPresets()
        defer { try? FileManager.default.removeItem(at: dir) }

        let shuffleReply = await state.respondToControl("shuffle-b")
        #expect(shuffleReply == "ok mixer-b Sample Specimen mix=0.50")
        #expect(state.mixer.b?.name == "Sample Specimen")

        state.waitForSamples = { requested, _ in
            .success(ViewportRenderer.SampleWaitResult(
                samples: requested ?? 256, target: 256, pixelSize: SIMD2(640, 480)
            ))
        }
        let waitReply = await state.respondToControl("wait-samples 32")
        #expect(waitReply == "ok samples=32/256 size=640x480")

        state.captureViewport = { _ in SIMD2(640, 480) }
        let capReply = await state.respondToControl("capture /tmp/test-shot.png")
        #expect(capReply == "ok 640x480 /tmp/test-shot.png")

        state.captureViewport = { _ in throw ViewportRenderer.ControlFailure("no frame drawn yet") }
        let failCap = await state.respondToControl("capture /tmp/test-shot.png")
        #expect(failCap == "error: no frame drawn yet")
    }

    /// Item 8: `save` requires `.foldscape` and `capture` requires `.png`, naming the expected
    /// extension in the error reply without touching the filesystem or viewport.
    @Test(.tags(.model)) func saveAndCaptureRejectWrongFileExtensions() async throws {
        let dir = try makeControlTempDir(prefix: "fc-ext-")
        defer { try? FileManager.default.removeItem(at: dir) }

        let state = AppState.forTests()
        var captureCalled = false
        state.captureViewport = { _ in
            captureCalled = true
            return SIMD2(64, 64)
        }

        let badSaveTxt = dir.appendingPathComponent("scene.txt")
        let saveTxtReply = await state.respondToControl("save \(badSaveTxt.path)")
        #expect(saveTxtReply.hasPrefix("error:"))
        #expect(saveTxtReply.contains(".foldscape"))
        #expect(FileManager.default.fileExists(atPath: badSaveTxt.path) == false)

        let badSaveNone = dir.appendingPathComponent("scene")
        let saveNoneReply = await state.respondToControl("save \(badSaveNone.path)")
        #expect(saveNoneReply.hasPrefix("error:"))
        #expect(saveNoneReply.contains(".foldscape"))
        #expect(FileManager.default.fileExists(atPath: badSaveNone.path) == false)

        let badCapJpg = dir.appendingPathComponent("shot.jpg")
        let capJpgReply = await state.respondToControl("capture \(badCapJpg.path)")
        #expect(capJpgReply.hasPrefix("error:"))
        #expect(capJpgReply.contains(".png"))
        #expect(captureCalled == false)

        let badCapNone = dir.appendingPathComponent("shot")
        let capNoneReply = await state.respondToControl("capture \(badCapNone.path)")
        #expect(capNoneReply.hasPrefix("error:"))
        #expect(capNoneReply.contains(".png"))
        #expect(captureCalled == false)

        // Case-insensitive matching still accepts uppercase extensions.
        let upperSave = dir.appendingPathComponent("SCENE.FOLDSCAPE")
        #expect(await state.respondToControl("save \(upperSave.path)") == "ok \(upperSave.path)")
        let upperCap = dir.appendingPathComponent("SHOT.PNG")
        #expect(await state.respondToControl("capture \(upperCap.path)") == "ok 64x64 \(upperCap.path)")
        #expect(captureCalled)
    }

    /// Item 7: `captureViewport` refuses to write a PNG when the scene has changed since the last
    /// frame drawn into the viewport, so pixels and embedded scene metadata never disagree.
    @Test(.tags(.gpu)) func captureViewportRefusesStaleFrameAfterSceneChange() async throws {
        let dir = try makeControlTempDir(prefix: "fc-cap-")
        defer { try? FileManager.default.removeItem(at: dir) }

        let viewport = await ViewportRendererTests.Viewport.compiled(debugView: .normals, width: 64, height: 64)
        defer { viewport.close() }
        let view = viewport.view, viewportRenderer: ViewportRenderer = viewport.renderer

        // Draw one frame for the initial scene and wait for the GPU command buffer to finish.
        viewportRenderer.draw(in: view)
        let firstWait = await viewportRenderer.waitForSamples(1, timeout: .seconds(5))
        view.isPaused = true
        _ = try firstWait.get()

        // Mutate the scene without drawing a new frame: capture must refuse the stale buffer.
        viewport.scene.fractal.scale = 2.0
        let staleURL = dir.appendingPathComponent("stale.png")
        do {
            _ = try await viewportRenderer.captureViewport(to: staleURL)
            Issue.record("Expected captureViewport to reject stale frame after scene change")
        } catch let failure as ViewportRenderer.ControlFailure {
            #expect(failure.description == "viewport hasn't drawn the current scene yet")
        }
        #expect(FileManager.default.fileExists(atPath: staleURL.path) == false)

        // Draw the updated scene and wait for it to finish; capture now succeeds with matching metadata.
        viewportRenderer.draw(in: view)
        let secondWait = await viewportRenderer.waitForSamples(1, timeout: .seconds(5))
        view.isPaused = true
        _ = try secondWait.get()

        let freshURL = dir.appendingPathComponent("fresh.png")
        let size = try await viewportRenderer.captureViewport(to: freshURL)
        #expect(size == SIMD2(64, 64))
        let embedded = try SceneFile.scene(fromImageAt: freshURL)
        #expect(embedded.fractal.scale == 2.0)
    }

    /// Review item 11: a `--control` launch uses an isolated `UserDefaults` suite and skips
    /// recording Open Recent entries so scripted runs never modify the owner's real preferences
    /// or Open Recent list.
    @Test(.tags(.model)) func controlLaunchIsolatesUserDefaultsAndSkipsOpenRecent() async throws {
        let dir = try makeControlTempDir(prefix: "fc-iso-")
        defer { try? FileManager.default.removeItem(at: dir) }

        let standardDefaults = UserDefaults.ephemeral()
        standardDefaults.set(64, forKey: "sampleTarget")
        standardDefaults.set(WorkspaceMode.edit.rawValue, forKey: "workspaceMode")
        standardDefaults.set(false, forKey: "showsStudioBrowser")

        let controlState = AppState.forLaunch(
            controlSocketPath: "/tmp/foldscape-control-test.sock",
            presetLibrary: .noPresets,
            standardDefaults: standardDefaults
        )
        defer { controlState.cleanupEphemeralDefaults() }
        // A `--control` launch refuses most commands while an alert is open anywhere in the
        // process, and `ControlAlertAndNoticeTests` runs real ones beside this test: its
        // `samples 256` was refused once in a full run (2027-01-01). Alerts are not this test's
        // subject, so it doesn't look for them.
        controlState.tracksModalAlerts = false

        var notedURLs: [URL] = []
        controlState.onNoteRecentFile = { notedURLs.append($0) }

        #expect(controlState.recordsRecentFiles == false)
        // Control state starts on fresh defaults and writes do not leak into standardDefaults.
        #expect(await controlState.respondToControl("samples 256") == "ok samples 256")
        #expect(await controlState.respondToControl("mode animate") == "ok mode animate")
        #expect(await controlState.respondToControl("appearance system") == "ok appearance system")
        #expect(standardDefaults.integer(forKey: "sampleTarget") == 64)
        #expect(standardDefaults.string(forKey: "workspaceMode") == WorkspaceMode.edit.rawValue)
        #expect(standardDefaults.bool(forKey: "showsStudioBrowser") == false)
        #expect(standardDefaults.string(forKey: "windowAppearance") == nil)

        // Saving and opening over --control must never touch Open Recent.
        let file = dir.appendingPathComponent("scripted.foldscape")
        #expect(await controlState.respondToControl("save \(file.path)") == "ok \(file.path)")
        #expect(await controlState.respondToControl("open \(file.path)") == "ok \(file.path)")
        #expect(notedURLs.isEmpty)

        // Interactive launches (no --control) still use standardDefaults and record Open Recent.
        let interactiveState = AppState.forLaunch(
            controlSocketPath: nil,
            presetLibrary: .noPresets,
            standardDefaults: standardDefaults
        )
        var interactiveNoted: [URL] = []
        interactiveState.onNoteRecentFile = { interactiveNoted.append($0) }
        #expect(interactiveState.recordsRecentFiles == true)
        #expect(interactiveState.viewport.sampleTarget == 64)
        interactiveState.viewport.sampleTarget = 128
        #expect(standardDefaults.integer(forKey: "sampleTarget") == 128)
        try interactiveState.writeFile(to: file)
        #expect(interactiveNoted == [file])
    }

    /// A view's `@AppStorage` (the inspector's open sections) writes the standard preferences
    /// unless the view is given the launch's own with `defaultAppStorage`: without it a
    /// `--control` run left the owner's sections open or closed as it left them.
    @Test(.tags(.model)) func theInspectorKeepsItsOpenSectionsWhereTheLaunchKeepsItsPreferences() throws {
        let contentView = InspectorCheckboxTests.uiFolder.appending(path: "ContentView.swift")
        let source = try String(contentsOf: contentView, encoding: .utf8)
        #expect(source.contains(".defaultAppStorage(state.userDefaults)"),
                "ContentView must give the inspector state.userDefaults as its default @AppStorage store")

        // And the store handed over is the throwaway one, not the one the launch was given.
        let standardDefaults = UserDefaults.ephemeral()
        let controlState = AppState.forLaunch(controlSocketPath: "/tmp/foldscape-control-test.sock",
                                              presetLibrary: .noPresets, standardDefaults: standardDefaults)
        defer { controlState.cleanupEphemeralDefaults() }
        controlState.userDefaults.set(true, forKey: "section.spaceWarp")
        #expect(standardDefaults.object(forKey: "section.spaceWarp") == nil)
        let interactiveState = AppState.forLaunch(controlSocketPath: nil, presetLibrary: .noPresets,
                                                  standardDefaults: standardDefaults)
        #expect(interactiveState.userDefaults === standardDefaults)
    }

    /// Only `Inspector` is given the launch's own store, so an `@AppStorage` anywhere else
    /// would write the owner's real preferences during a `--control` run. A new preference
    /// goes on one of `AppState`'s area objects instead (`docs/how-it-works.md`, "Viewing
    /// choices").
    @Test(.tags(.model)) func onlyTheInspectorKeepsValuesInAppStorage() throws {
        let files = try #require(FileManager.default.enumerator(at: InspectorCheckboxTests.appFolder,
                                                                includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        #expect(files.count > 50, "found the app's sources")
        var inspectorHasSome = false
        for file in files {
            let uses = try String(contentsOf: file, encoding: .utf8).contains("@AppStorage(")
            if file.lastPathComponent == "Inspector.swift" {
                inspectorHasSome = uses
            } else {
                #expect(!uses, "\(file.lastPathComponent) uses @AppStorage: keep the value on an AppState area object")
            }
        }
        #expect(inspectorHasSome, "the check still finds the inspector's own")
    }

    @Test(.tags(.model)) func openRejectsUnsupportedExtensionsAndDirectories() async throws {
        let dir = try makeControlTempDir(prefix: "fc-open-guard-")
        defer { try? FileManager.default.removeItem(at: dir) }

        let state = AppState.forTests()
        let txtFile = dir.appendingPathComponent("notes.txt")
        try Data("hello".utf8).write(to: txtFile)
        let txtReply = await state.respondToControl("open \(txtFile.path)")
        #expect(txtReply.hasPrefix("error:"))
        #expect(txtReply.contains(".foldscape"))

        let fakeSceneDir = dir.appendingPathComponent("folder.foldscape", isDirectory: true)
        try FileManager.default.createDirectory(at: fakeSceneDir, withIntermediateDirectories: true)
        let dirReply = await state.respondToControl("open \(fakeSceneDir.path)")
        #expect(dirReply.hasPrefix("error:"))
        #expect(dirReply.contains("regular file"))
    }

    @Test(.tags(.model)) func mutateDuringPlaybackErrorsWhenNothingApplied() async {
        let state = AppState.forTests()
        state.addKey()
        state.currentTime = 2
        var second = state.scene.fractal
        second.scale = 2.4
        state.set(\.fractal, to: second, actionName: "Scale")
        state.currentTime = 0
        state.play()
        #expect(state.isPlaying)

        // Probe returns nil (no visible mutation): must return error even though playback paused
        // at a different time than before playback started.
        state.resolveMutation = { _, _, _, _, _, _ in nil }
        let reply = await state.respondToControl("mutate shape gentle")
        #expect(state.isPlaying == false)
        #expect(reply.hasPrefix("error:"))
    }

    @Test(.tags(.model)) func mutatingControlCommandsCommitActiveTextEditBeforeRunning() async {
        let state = AppState.forTests()
        let window = NSWindow(
            contentRect: NSRect(x: -2000, y: -2000, width: 200, height: 60),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        let field = NSTextField(frame: NSRect(x: 10, y: 10, width: 180, height: 24))
        window.contentView?.addSubview(field)
        window.orderBack(nil)
        defer { window.close() }

        #expect(window.makeFirstResponder(field))
        #expect(FileMenu.isTyping)

        let reply = await state.respondToControl("pin")
        #expect(reply.hasPrefix("ok "))
        #expect(FileMenu.isTyping == false)
        #expect(state.studio.snapshots.count == 1)
    }

    @Test(.tags(.model)) func renderRejectsInvalidPathsAndBusyStateWithoutStarting() async throws {
        let dir = try makeControlTempDir(prefix: "fc-render-guard-")
        defer { try? FileManager.default.removeItem(at: dir) }

        let state = AppState.forTests()
        var started = false
        state.makeFinalRender = { _, _, _, _, _ in
            started = true
            fatalError("makeFinalRender must not be called when validation fails")
        }

        let jpgURL = dir.appendingPathComponent("shot.jpg")
        let jpgReply = await state.respondToControl("render \(jpgURL.path) 64 48 16")
        #expect(jpgReply == "error: render path must end with .png")

        let dirPNG = dir.appendingPathComponent("folder.png", isDirectory: true)
        try FileManager.default.createDirectory(at: dirPNG, withIntermediateDirectories: true)
        let dirReply = await state.respondToControl("render \(dirPNG.path) 64 48 16")
        #expect(dirReply.hasPrefix("error: render path is a directory"))

        let trailingSlash = dir.appendingPathComponent("trailing.png").path + "/"
        let slashReply = await state.respondToControl("render \(trailingSlash) 64 48 16")
        #expect(slashReply.hasPrefix("error: render path is a directory"))

        let missingParent = dir.appendingPathComponent("missing/shot.png")
        let missingReply = await state.respondToControl("render \(missingParent.path) 64 48 16")
        #expect(missingReply.hasPrefix("error: destination folder does not exist"))

        let validURL = dir.appendingPathComponent("valid.png")
        state.isSavingFinalRender = true
        let busyReply = await state.respondToControl("render \(validURL.path) 64 48 16")
        #expect(busyReply == "error: another render is already running")
        state.isSavingFinalRender = false

        state.makeFinalRender = nil
        let notReadyReply = await state.respondToControl("render \(validURL.path) 64 48 16")
        #expect(notReadyReply == "error: renderer is not ready")

        #expect(started == false)
        #expect(state.finalRenderOutcome == nil)
        #expect(state.unsavedFinalRender == nil)
    }

    /// Exact-size control render freezes `shownScene` (mixer on, Solo ignored), matches a direct
    /// `FinalRender` bit-for-bit in both adaptive and uniform modes, reopens cleanly, and reports
    /// busy, cancelled, unsaved-render, and failed-save states without dialogs or leftover banners.
    @Test(.tags(.gpu)) func renderMatchesManualFinalRenderReopensAndHandlesBusyCancelAndSaveFailure() async throws {
        let dir = try makeControlTempDir(prefix: "fc-render-gpu-")
        defer { try? FileManager.default.removeItem(at: dir) }

        let renderer = ReferenceImageTests.renderer
        let state = AppState.forTests()
        state.makeFinalRender = { scene, size, samples, randomOffset, adaptive in
            FinalRender(renderer: renderer, scene: scene, width: size.x, height: size.y,
                        samples: samples, randomOffset: randomOffset, adaptiveSampling: adaptive)
        }

        // Mix toward an altered B scene and hold Solo so we prove `render` freezes `shownScene`
        // (ignoring Solo, matching `Render Final Image`).
        var sceneB = SceneModel()
        sceneB.fractal.scale = 2.35
        sceneB.post.exposure = 0.35
        state.fillMixerB(named: "Alt", from: sceneB, actionName: "Load B")
        var mixed = state.mixer
        mixed.amount = 0.4
        state.setMixer(mixed, actionName: "Mix")
        state.viewport.soloedSource = .light(.sun)
        let expectedScene = state.shownScene
        #expect(expectedScene != state.liveScene)

        // 1. Portrait adaptive render (default mode) matches a direct adaptive FinalRender bit-for-bit.
        let adaptiveURL = dir.appendingPathComponent("House of Windows.png")
        let adaptiveReply = await state.respondToControl("render \(adaptiveURL.path) 72 90 32")
        #expect(adaptiveReply == "ok 72x90 samples=32 \(adaptiveURL.path)")
        #expect(state.isRendering == false)
        #expect(state.finalRenderOutcome == nil)
        #expect(state.unsavedFinalRender == nil)

        let manualAdaptiveURL = dir.appendingPathComponent("manual-adaptive.png")
        let manualAdaptive = FinalRender(renderer: renderer, scene: expectedScene, width: 72, height: 90,
                                         samples: 32, adaptiveSampling: true)
        try await manualAdaptive.run()
        try await manualAdaptive.save(as: .png, to: manualAdaptiveURL)
        let renderedAdaptive = try #require(PixelImage(contentsOf: adaptiveURL))
        let directAdaptive = try #require(PixelImage(contentsOf: manualAdaptiveURL))
        #expect(renderedAdaptive.width == 72 && renderedAdaptive.height == 90)
        #expect(renderedAdaptive.bytes == directAdaptive.bytes)

        // Reopen the rendered PNG in a fresh AppState and confirm the embedded scene matches.
        let reopened = AppState.forTests()
        #expect(await reopened.respondToControl("open \(adaptiveURL.path)") == "ok \(adaptiveURL.path)")
        #expect(reopened.scene == expectedScene)

        // 2. Explicit uniform mode + uppercase .PNG matches a direct uniform FinalRender bit-for-bit.
        let uniformURL = dir.appendingPathComponent("UNIFORM.PNG")
        let uniformReply = await state.respondToControl("render \(uniformURL.path) 64 80 4 uniform")
        #expect(uniformReply == "ok 64x80 samples=4 \(uniformURL.path)")

        let manualUniformURL = dir.appendingPathComponent("manual-uniform.png")
        let manualUniform = FinalRender(renderer: renderer, scene: expectedScene, width: 64, height: 80,
                                        samples: 4, adaptiveSampling: false)
        try await manualUniform.run()
        try await manualUniform.save(as: .png, to: manualUniformURL)
        #expect(try #require(PixelImage(contentsOf: uniformURL)).bytes
                == (try #require(PixelImage(contentsOf: manualUniformURL))).bytes)

        // 3. Busy refusal while a render is paused in flight, followed by clean cancellation.
        // Keep refreshing `renderProgress.report(..., isPreview: true)` so `isFollowingTheMouse`'s
        // 0.5 s freshness window cannot expire under parallel test load before cancellation runs.
        let cancelledURL = dir.appendingPathComponent("cancelled.png")
        let keepPreviewAlive = {
            state.viewport.renderProgress.report(samples: 1, target: 32, isPreview: true,
                                        pixelSize: SIMD2(64, 64), previewScale: 2)
        }
        keepPreviewAlive()
        let inFlight = Task {
            await state.respondToControl("render \(cancelledURL.path) 64 64 16")
        }
        let pauseDeadline = ContinuousClock.now + .seconds(15)
        while state.finalRender?.isPaused != true && ContinuousClock.now < pauseDeadline {
            keepPreviewAlive()
            try? await Task.sleep(for: .milliseconds(10))
        }
        try #require(state.finalRender?.isPaused == true)
        keepPreviewAlive()
        let concurrentReply = await state.respondToControl("render \(dir.appendingPathComponent("second.png").path) 64 64 4")
        #expect(concurrentReply == "error: another render is already running")

        state.cancelFinalRender()
        let cancelReply = await inFlight.value
        #expect(cancelReply == "error: render was cancelled")
        #expect(FileManager.default.fileExists(atPath: cancelledURL.path) == false)
        #expect(state.isRendering == false)
        #expect(state.finalRenderOutcome == nil)
        #expect(state.unsavedFinalRender == nil)

        // 4. An unsaved interactive final render blocks control renders without dropping it.
        let kept = FinalRender(renderer: renderer, scene: expectedScene, width: 32, height: 32, samples: 1)
        state.unsavedFinalRender = kept
        let keptReply = await state.respondToControl("render \(dir.appendingPathComponent("blocked.png").path) 32 32 1")
        #expect(keptReply == "error: an unsaved final render is waiting in the strip")
        #expect(state.unsavedFinalRender === kept)
        state.unsavedFinalRender = nil

        // 5. Failed save (read-only folder) returns an error without keeping unsavedFinalRender.
        let readOnlyDir = dir.appendingPathComponent("ro", isDirectory: true)
        try FileManager.default.createDirectory(at: readOnlyDir, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: readOnlyDir.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: readOnlyDir.path) }
        state.viewport.renderProgress.report(samples: 1, target: 32, isPreview: false,
                                    pixelSize: SIMD2(64, 64), previewScale: 1)
        let failSaveReply = await state.respondToControl("render \(readOnlyDir.appendingPathComponent("fail.png").path) 32 32 1")
        #expect(failSaveReply.hasPrefix("error:"))
        #expect(state.isRendering == false)
        #expect(state.unsavedFinalRender == nil)
        #expect(state.finalRenderOutcome == nil)
    }
}

/// Renderer-level control channel tests against a real `ViewportRenderer` and offscreen `MTKView`
/// (`waitForSamples` met, timed out, and scene changed mid-wait; `captureViewport` PNG size and
/// embedded scene metadata).
@Suite(.tags(.gpu))
@MainActor
struct ViewportRendererControlTests {
    @Test func waitForSamplesResolvesAsyncAndImmediateWhenMet() async throws {
        let harness = await ViewportRendererTests.Viewport.compiled(debugView: .normals)
        defer { harness.close() }

        // Async path: start waiting before any frame is drawn, then draw one frame.
        let waitTask = Task { await harness.renderer.waitForSamples(1, timeout: .seconds(30)) }
        await Task.yield()
        harness.renderer.draw(in: harness.view)

        let asyncResult = try await waitTask.value.get()
        harness.view.isPaused = true
        #expect(asyncResult.samples == 1)
        #expect(asyncResult.target == 1)
        #expect(asyncResult.pixelSize == SIMD2(64, 48))

        // Immediate fast path: calling waitForSamples again once converged succeeds without redrawing.
        let immediateResult = try await harness.renderer.waitForSamples(nil, timeout: .seconds(30)).get()
        harness.view.isPaused = true
        #expect(immediateResult.samples == 1)
        #expect(immediateResult.target == 1)
        #expect(immediateResult.pixelSize == SIMD2(64, 48))
    }

    @Test func waitForSamplesTimesOutWhenTargetNotReached() async {
        // A target no run reaches. The test drives no frames, but waiting wakes the view and an
        // awake view may draw by itself: with a target of 32 and 16 asked for, this failed once
        // in a full run beside another copy of the app (2027-01-01). The likely cause, not
        // confirmed: on a busy main thread the 40 ms ran long enough for 16 frames to be drawn.
        let far = 1_000_000
        let harness = await ViewportRendererTests.Viewport.compiled(debugView: .shaded, sampleTarget: far)
        defer { harness.close() }

        let result = await harness.renderer.waitForSamples(far, timeout: .milliseconds(40))
        harness.view.isPaused = true
        switch result {
        case .success(let met):
            Issue.record("Expected timeout, got success with \(met.samples)/\(met.target) samples")
        case .failure(let failure):
            #expect(failure.description.contains("timed out"),
                    "unexpected error message: \(failure.description)")
        }
    }

    @Test func waitForSamplesWaitsForNewSceneWhenSceneChangesMidWait() async throws {
        /// A viewport with a waiter registered and a frame of the first scene on the GPU, not
        /// yet answered. The waiter wakes the view once its task runs, and one yield doesn't
        /// promise that on a busy main thread (this failed once in a full run, 2026-12-23), so
        /// the waking itself is waited for. But the waiter can be answered before this test
        /// gets its next turn, with the view paused again and nothing left to test: seen three
        /// times in full runs on 2027-01-01, once after a whole minute's wait. (The awake view
        /// draws the first scene by itself.) Then it starts again with a new viewport.
        ///
        /// The frame is asked for until one is on the GPU: the view has no drawable to give now
        /// and then, and `draw` returns without drawing. The scene changed after such a draw
        /// left no stale frame at all: the awake view then drew the new scene by itself, that
        /// frame rightly answered the waiter, and this test called it stale (made to happen by
        /// having `draw` skip one drawable; the one way found to the failure seen once in a
        /// full run, 2027-01-01). Whose frame it is doesn't matter, this test's or one the view
        /// drew: the scene is still the first.
        final class Waiting {
            var finished = false
        }
        struct NeverWoke: Error {}
        struct NeverDrew: Error {}
        typealias Answer = Result<ViewportRenderer.SampleWaitResult, ViewportRenderer.ControlFailure>
        func viewportWithAWaiter() async throws -> (ViewportRendererTests.Viewport, Task<Answer, Never>, Waiting)? {
            let harness = await ViewportRendererTests.Viewport.compiled(debugView: .normals)
            let waiting = Waiting()
            let waitTask = Task {
                let res = await harness.renderer.waitForSamples(1, timeout: .seconds(30))
                waiting.finished = true
                return res
            }
            // Out of time with the view still asleep: a failure (the wait recorded it), not a
            // case to start again.
            guard await waitByYielding(until: { !harness.view.isPaused || waiting.finished }) else {
                harness.close()
                throw NeverWoke()
            }
            // Shorter than the waiter's own 30 s: a view that never gives a drawable ends here as
            // `NeverDrew`, not as the waiter's timeout taken for an early answer and tried again.
            guard await waitByYielding(atMost: 20, until: {
                if waiting.finished { return true }
                if !harness.renderer.frameInFlight { harness.renderer.draw(in: harness.view) }
                return harness.renderer.frameInFlight
            }) else {
                harness.close()
                throw NeverDrew()
            }
            if waiting.finished {
                // Answered early: it must at least be a true answer, a frame of the scene.
                let early = await waitTask.value
                #expect((try? early.get().samples) == 1, "answered early, and not with a frame: \(early)")
                harness.close()
                return nil
            }
            return (harness, waitTask, waiting)
        }
        var ready = try await viewportWithAWaiter()
        for _ in 0..<9 where ready == nil { ready = try await viewportWithAWaiter() }
        let (harness, waitTask, waiting) = try #require(ready, "the waiter was answered early ten times in a row")
        defer { harness.close() }

        // With the initial scene's frame on the GPU, mutate the scene synchronously on @MainActor
        // before the GPU completion handler can run: completing the stale scene's frame must NOT
        // satisfy waitForSamples.
        #expect(harness.view.isPaused == false)
        try #require(harness.renderer.frameInFlight && !waiting.finished,
                     "this test lost its turn between the first scene's frame going out and the scene change")
        // The view's own ticks stay away until that frame is done. One with the new scene starts
        // the picture again, and the stale frame then finds no sample counted, whatever the
        // waiter's own check of the scene does: the check this test is for. (Asleep is not
        // enough: a paused view was seen to tick once more.)
        harness.view.delegate = nil
        let completed = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            var resumed = false
            let timeout = DispatchWorkItem {
                guard !resumed else { return }
                resumed = true
                harness.renderer.onFrameCompleted = nil
                continuation.resume(returning: false)
            }
            harness.renderer.onFrameCompleted = {
                guard !resumed else { return }
                resumed = true
                timeout.cancel()
                harness.renderer.onFrameCompleted = nil
                continuation.resume(returning: true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(30), execute: timeout)
            var updated = SceneModel()
            updated.fractal.scale = 2.15
            harness.scene = updated
        }

        #expect(completed, "initial frame did not complete in time")
        #expect(waiting.finished == false, "waitForSamples resolved on a stale frame after the scene changed")

        // Drawing the updated scene now satisfies the pending waiter. With its ticks back, the
        // view draws by itself if this draw gets no drawable.
        harness.view.delegate = harness.renderer
        harness.renderer.draw(in: harness.view)
        let result = try await waitTask.value.get()
        harness.view.isPaused = true
        #expect(waiting.finished == true)
        #expect(result.samples == 1)
        #expect(result.pixelSize == SIMD2(64, 48))
    }

    @Test func captureViewportWritesPNGWithExactSizeAndEmbeddedScene() async throws {
        let dir = try makeControlTempDir(prefix: "fc-vrcap-")
        defer { try? FileManager.default.removeItem(at: dir) }

        var scene = SceneModel()
        scene.fractal.scale = 2.25
        scene.lighting.sunAzimuth = 73
        scene.post.exposure = 0.4

        let harness = await ViewportRendererTests.Viewport.compiled(debugView: .normals, width: 80, height: 56, scene: scene)
        defer { harness.close() }

        harness.renderer.draw(in: harness.view)
        _ = try await harness.renderer.waitForSamples(1, timeout: .seconds(30)).get()
        harness.view.isPaused = true

        let outputURL = dir.appendingPathComponent("viewport.png")
        let reportedSize = try await harness.renderer.captureViewport(to: outputURL)
        #expect(reportedSize == SIMD2(80, 56))

        let decodedImage = try #require(PixelImage(contentsOf: outputURL))
        #expect(decodedImage.width == 80)
        #expect(decodedImage.height == 56)
        // Confirm the PNG contains actual rendered fractal pixels, not a blank/uniform buffer.
        let nonUniformPixels = stride(from: 4, to: decodedImage.bytes.count, by: 4).count { idx in
            decodedImage.bytes[idx] != decodedImage.bytes[0]
                || decodedImage.bytes[idx + 1] != decodedImage.bytes[1]
                || decodedImage.bytes[idx + 2] != decodedImage.bytes[2]
        }
        #expect(nonUniformPixels > 100, "expected rendered pixels in captured PNG, got \(nonUniformPixels) varying pixels")

        let embedded = try SceneFile.scene(fromImageAt: outputURL)
        #expect(embedded.fractal.scale == scene.fractal.scale)
        #expect(embedded.lighting.sunAzimuth == scene.lighting.sunAzimuth)
        #expect(embedded.post.exposure == scene.post.exposure)
    }
}
