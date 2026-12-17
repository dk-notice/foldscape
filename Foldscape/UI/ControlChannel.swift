import Darwin
import Foundation
import Synchronization

/// A local UNIX-domain socket a running window listens on when launched with `--control`, so
/// commands can be sent from a terminal, script, or test (`scripts/control.sh`): one connection
/// per command, one line in, one reply out, then the connection closes.
///
/// Only programs on this Mac running as the same user can open the socket file; nothing listens
/// on the network, and normal launches without `--control` open no socket and start no thread.
/// Ported from the owner's `dk-notice/antikythera` control channel.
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
    private let listener: Int32
    /// Socket file inode, so `close()` unlinks only the file this channel created and never
    /// deletes a newer window's socket at the same path.
    private let inode: ino_t
    /// Coordinates who closes `listener`: the accept thread once `close()` calls `shutdown`, or
    /// `close()` itself if the accept thread has already exited. Prevents closing a descriptor
    /// number after another socket has reused it.
    private let lifecycle = Mutex((closing: false, threadGone: false))

    /// Starts listening at `path`, replacing a stale socket left by an earlier crashed run,
    /// refusing to disturb an active listener or any non-socket file. Each complete line is
    /// dispatched asynchronously to `respond` so slow commands (`wait-samples`, `capture`) never
    /// block accepting subsequent connections.
    init(path: String, timeout: Duration = defaultTimeout,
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

        var status = stat()
        lstat(path, &status)
        self.path = path
        self.listener = listener
        self.inode = status.st_ino

        let thread = Thread { [self] in
            while true {
                let connection = accept(listener, nil, nil)
                if connection < 0 {
                    let error = errno
                    let stop = lifecycle.withLock { state -> Bool in
                        if state.closing {
                            Darwin.close(listener)
                        } else if error == EINTR || error == ECONNABORTED {
                            return false
                        }
                        state.threadGone = true
                        return true
                    }
                    if stop { return }
                    continue
                }
                var sendTimeout = Self.socketTimeout(timeout)
                setsockopt(connection, SOL_SOCKET, SO_SNDTIMEO, &sendTimeout, socklen_t(MemoryLayout<timeval>.size))
                let line = Self.readLine(connection, until: .now + timeout)
                Task {
                    let reply = switch line {
                    case .line(let text): await respond(text)
                    case .tooLong: "error: a line is at most \(Self.maxLineLength) bytes; nothing was run"
                    case .unfinished: "error: a line must end with a newline and arrive within \(timeout); nothing was run"
                    }
                    Self.write(reply + "\n", to: connection)
                    Darwin.close(connection)
                }
            }
        }
        thread.name = "Foldscape Control Channel"
        thread.start()
    }

    /// Stops listening and removes the socket file if its inode still matches this channel's file.
    func close() {
        lifecycle.withLock { state in
            guard !state.closing else { return }
            state.closing = true
            if state.threadGone {
                Darwin.close(listener)
            } else {
                shutdown(listener, SHUT_RDWR)
            }
        }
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
