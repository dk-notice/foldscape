import Darwin
import Dispatch
import Foundation
import Synchronization

/// A local UNIX-domain socket a running window listens on when launched with `--control`, so
/// commands can be sent from a terminal, script, or test (`scripts/control.sh`): one connection
/// per command, one line in, one reply out, then the connection closes.
///
/// Only programs on this Mac running as the same user can open the socket file; nothing listens
/// on the network, and normal launches without `--control` open no socket and start no queue.
/// Hardened with a per-user socket path, `0600` permissions, stale-socket `lstat` verification,
/// single-owner `DispatchSourceRead` cleanup, whole-line length/time bounds, a concurrent-client
/// cap, and descriptor-exhaustion backoff.
nonisolated final class ControlChannel: Sendable {
    /// Default socket path when `--control` is given without a path: inside macOS's per-user
    /// temporary folder (`/var/folders/.../T/`), not shared `/tmp`. `scripts/control.sh` finds
    /// the same folder with `getconf DARWIN_USER_TEMP_DIR`. Uses `confstr` rather than `$TMPDIR`,
    /// which an app launched via `open` or Finder may not inherit.
    static var defaultPath: String {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        let length = confstr(_CS_DARWIN_USER_TEMP_DIR, &buffer, buffer.count)
        let folder = length > 0 && length <= buffer.count
            ? String(decoding: buffer.prefix(length - 1).map { UInt8(bitPattern: $0) }, as: UTF8.self)
            : NSTemporaryDirectory()
        return (folder.hasSuffix("/") ? folder : folder + "/") + "foldscape.sock"
    }

    /// Maximum accepted command line length in bytes; longer lines are refused without running.
    static let maxLineLength = 4096

    /// Maximum number of client connections handled concurrently; extra connections are refused
    /// immediately so stalled clients cannot exhaust file descriptors or I/O threads.
    static let defaultMaxConcurrentConnections = 16

    /// Deadline for a client to finish sending one full newline-terminated line, and for each
    /// reply write to complete.
    static let defaultTimeout = Duration.seconds(5)

    /// Parses `--control` / `--control <path>` / `--control=<path>` from launch arguments.
    /// Returns `nil` when `--control` is absent (normal launches stay completely off).
    static func launchSocketPath(arguments: [String] = CommandLine.arguments) -> String? {
        let args = Array(arguments.dropFirst())
        var index = 0
        while index < args.count {
            let arg = args[index]
            if arg == "--control" {
                if index + 1 < args.count {
                    let next = args[index + 1]
                    if !next.isEmpty && !next.hasPrefix("-") {
                        return next
                    }
                }
                return defaultPath
            }
            if arg.hasPrefix("--control=") {
                let value = String(arg.dropFirst("--control=".count))
                return value.isEmpty ? defaultPath : value
            }
            index += 1
        }
        return nil
    }

    let path: String
    /// Socket file inode, so `close()` unlinks only the file this channel created and never
    /// deletes a newer window's socket at the same path.
    private let inode: ino_t
    /// GCD read source on the non-blocking listening socket; its cancel handler is the single
    /// owner that calls `Darwin.close(listener)`, preventing fd reuse races and Darwin's
    /// `shutdown()`-on-listening-AF_UNIX `ENOTCONN` leak.
    private let acceptSource: any DispatchSourceRead
    /// Reference-boxed mutex shared between `ControlChannel.close()` and the GCD handlers without
    /// capturing `self` (avoiding a retain cycle on the non-copyable `Mutex`).
    private final class ChannelState: Sendable {
        struct Values {
            var isClosed = false
            var isSuspended = false
            var activeConnections = 0
        }
        let values = Mutex(Values())
    }
    private let channelState = ChannelState()

    /// Starts listening at `path`, replacing a stale socket left by an earlier crashed run,
    /// refusing to disturb an active listener or any non-socket file. Accepted connections are
    /// read and written on a concurrent background I/O queue so a stalled or trickling client
    /// never blocks accepting new connections or ties up Swift's cooperative thread pool.
    /// `onReplyWritten`, if provided, runs right after a parsed command's reply has been written and
    /// its client socket closed (receiving the command line, used by `quit` so the app terminates
    /// deterministically with no fixed delay).
    init(path: String, timeout: Duration = defaultTimeout,
         maxConcurrentConnections: Int = defaultMaxConcurrentConnections,
         onReplyWritten: (@Sendable (String) -> Void)? = nil,
         respond: @escaping @Sendable (String) async -> String) throws {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let capacity = MemoryLayout.size(ofValue: address.sun_path)
        guard !path.isEmpty, path.utf8.count < capacity else {
            throw ControlError("control socket path must be 1 to \(capacity - 1) bytes: \(path)")
        }
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in
            buffer.copyBytes(from: path.utf8)
            buffer[path.utf8.count] = 0
        }

        // Ignore SIGPIPE process-wide: a client disconnecting early (including the `someoneIsListening`
        // probe from a second window) must make `write()` fail with EPIPE rather than kill the app.
        signal(SIGPIPE, SIG_IGN)

        if Self.someoneIsListening(at: address) {
            throw ControlError("another window is already listening at \(path): quit it, or use --control <other path>")
        }

        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        guard listener >= 0 else {
            throw ControlError("couldn't create socket: \(Self.lastError)")
        }

        // Replace only a stale UNIX socket; refuse to remove regular files, directories, or symlinks.
        var existing = stat()
        if lstat(path, &existing) == 0 {
            guard existing.st_mode & S_IFMT == S_IFSOCK else {
                Darwin.close(listener)
                throw ControlError("\(path) is not a socket, so it is left alone: use --control <other path>")
            }
            unlink(path)
        }

        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(listener, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        // Restrict permissions to owner-only before `listen()` allows connections.
        guard bound == 0, chmod(path, 0o600) == 0, listen(listener, 8) == 0 else {
            let error = Self.lastError
            if bound == 0 { unlink(path) }
            Darwin.close(listener)
            throw ControlError("couldn't listen at \(path): \(error)")
        }

        // Non-blocking listener so the GCD read source drains all ready connections cleanly and
        // cancels immediately on `close()`.
        let flags = fcntl(listener, F_GETFL, 0)
        guard flags >= 0, fcntl(listener, F_SETFL, flags | O_NONBLOCK) == 0 else {
            let error = Self.lastError
            unlink(path)
            Darwin.close(listener)
            throw ControlError("couldn't configure socket: \(error)")
        }

        var status = stat()
        lstat(path, &status)
        self.path = path
        self.inode = status.st_ino

        let acceptQueue = DispatchQueue(label: "io.github.dk-notice.Foldscape.control.accept", qos: .userInitiated)
        let ioQueue = DispatchQueue(label: "io.github.dk-notice.Foldscape.control.io", qos: .userInitiated,
                                    attributes: .concurrent)
        let source = DispatchSource.makeReadSource(fileDescriptor: listener, queue: acceptQueue)
        self.acceptSource = source
        let maxConnections = max(maxConcurrentConnections, 1)
        let state = self.channelState

        // Capture only values (never `self`) so `ControlChannel` has no retain cycle and cancels
        // cleanly on `close()` or `deinit`.
        source.setEventHandler {
            while true {
                let connection = accept(listener, nil, nil)
                if connection < 0 {
                    let error = errno
                    if error == EAGAIN || error == EWOULDBLOCK { return }
                    if error == EINTR || error == ECONNABORTED || error == ENOTCONN { continue }
                    // Transient descriptor/buffer exhaustion (e.g. EMFILE/ENFILE) or other accept
                    // error: suspend briefly inside the lock so `close()` can never race resume/cancel.
                    let shouldScheduleResume = state.values.withLock { current -> Bool in
                        guard !current.isClosed, !current.isSuspended else { return false }
                        current.isSuspended = true
                        source.suspend()
                        return true
                    }
                    if shouldScheduleResume {
                        acceptQueue.asyncAfter(deadline: .now() + .milliseconds(100)) {
                            state.values.withLock { current in
                                guard !current.isClosed, current.isSuspended else { return }
                                current.isSuspended = false
                                source.resume()
                            }
                        }
                    }
                    return
                }
                let accepted = state.values.withLock { current -> Bool in
                    guard current.activeConnections < maxConnections else { return false }
                    current.activeConnections += 1
                    return true
                }
                guard accepted else {
                    let rejectFlags = fcntl(connection, F_GETFL, 0)
                    if rejectFlags >= 0 { _ = fcntl(connection, F_SETFL, rejectFlags | O_NONBLOCK) }
                    let message = Array("error: too many concurrent connections\n".utf8)
                    _ = message.withUnsafeBytes { Darwin.write(connection, $0.baseAddress, $0.count) }
                    Darwin.close(connection)
                    continue
                }
                // Clear O_NONBLOCK on the accepted socket (Darwin may inherit it from listener)
                // so per-connection SO_RCVTIMEO / SO_SNDTIMEO govern blocking reads and writes.
                let connFlags = fcntl(connection, F_GETFL, 0)
                if connFlags >= 0 && (connFlags & O_NONBLOCK) != 0 {
                    _ = fcntl(connection, F_SETFL, connFlags & ~O_NONBLOCK)
                }
                ioQueue.async {
                    var sendTimeout = Self.socketTimeout(timeout)
                    setsockopt(connection, SOL_SOCKET, SO_SNDTIMEO, &sendTimeout, socklen_t(MemoryLayout<timeval>.size))
                    let line = Self.readLine(connection, until: .now + timeout)
                    Task {
                        let reply = switch line {
                        case .line(let text): await respond(text)
                        case .tooLong: "error: a line is at most \(Self.maxLineLength) bytes; nothing was run"
                        case .unfinished: "error: a line must end with a newline and arrive within \(timeout); nothing was run"
                        }
                        ioQueue.async {
                            Self.write(reply + "\n", to: connection)
                            Darwin.close(connection)
                            state.values.withLock { $0.activeConnections -= 1 }
                            if case .line(let text) = line {
                                onReplyWritten?(text)
                            }
                        }
                    }
                }
            }
        }
        source.setCancelHandler {
            Darwin.close(listener)
        }
        source.resume()
    }

    /// Current number of accepted connections being serviced (for tests).
    var activeConnectionCount: Int {
        channelState.values.withLock { $0.activeConnections }
    }

    /// Stops listening, closes the listener descriptor via the source's cancel handler, and
    /// removes the socket file if its inode still matches this channel's file.
    func close() {
        let shouldUnlink = channelState.values.withLock { current -> Bool in
            guard !current.isClosed else { return false }
            current.isClosed = true
            acceptSource.cancel()
            if current.isSuspended {
                current.isSuspended = false
                acceptSource.resume()
            }
            return true
        }
        guard shouldUnlink else { return }
        var status = stat()
        if lstat(path, &status) == 0 && status.st_ino == inode {
            unlink(path)
        }
    }

    deinit {
        close()
    }

    /// Returns true if an active listener accepts a connection at `address`.
    private static func someoneIsListening(at address: sockaddr_un) -> Bool {
        let probe = socket(AF_UNIX, SOCK_STREAM, 0)
        guard probe >= 0 else { return false }
        defer { Darwin.close(probe) }
        var address = address
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(probe, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) == 0
            }
        }
    }

    private enum Received {
        case line(String)
        case tooLong
        case unfinished
    }

    /// Reads one newline-terminated line by `deadline`, updating `SO_RCVTIMEO` to the remaining
    /// time before every byte so slow trickles still obey one whole-line deadline.
    private static func readLine(_ connection: Int32, until deadline: ContinuousClock.Instant) -> Received {
        var bytes: [UInt8] = []
        var byte: UInt8 = 0
        while true {
            let left = deadline - .now
            guard left > .zero else { return .unfinished }
            var wait = socketTimeout(left)
            setsockopt(connection, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
            let count = read(connection, &byte, 1)
            if count < 0 && errno == EINTR { continue }
            guard count == 1 else { return .unfinished }
            if byte == UInt8(ascii: "\n") {
                if bytes.last == UInt8(ascii: "\r") { bytes.removeLast() }
                return .line(String(decoding: bytes, as: UTF8.self))
            }
            if bytes.count == maxLineLength { return .tooLong }
            bytes.append(byte)
        }
    }

    /// Converts a `Duration` to a `timeval` of at least 1 microsecond (0 means wait forever).
    private static func socketTimeout(_ duration: Duration) -> timeval {
        let (seconds, attoseconds) = duration.components
        let microseconds = max(Int64(seconds) * 1_000_000 + attoseconds / 1_000_000_000_000, 1)
        return timeval(tv_sec: Int(microseconds / 1_000_000), tv_usec: Int32(microseconds % 1_000_000))
    }

    private static func write(_ text: String, to connection: Int32) {
        var bytes = Array(text.utf8)[...]
        while !bytes.isEmpty {
            let written = bytes.withUnsafeBytes { Darwin.write(connection, $0.baseAddress, $0.count) }
            if written < 0 && errno == EINTR { continue }
            if written <= 0 { return }
            bytes = bytes.dropFirst(written)
        }
    }

    private static var lastError: String { String(cString: strerror(errno)) }
}
