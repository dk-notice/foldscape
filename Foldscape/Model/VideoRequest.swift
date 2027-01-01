import Foundation

/// A video asked for by name over the control channel (step 65g): `video check|start <path>
/// [name=value …]`. The path comes first and may hold spaces; the options are read from the
/// right, as `render`'s numbers are. An option left out takes `VideoRenderSettings`' own
/// default, not what the Render Video dialog last held, so one line always means one video.
///
/// `nonisolated` because the model is plain data (see `OrbitCamera`).
nonisolated struct VideoRequest: Equatable, Sendable {
    var path: String
    var settings = VideoRenderSettings()
    var onExisting: VideoRenderPlan.OnExisting?
    var allowsLowDisk = false
    /// `video check` only: also run the trial render for a time estimate.
    var wantsEstimate = false

    static let optionNames = ["format", "size", "half", "fps", "samples", "adaptive", "from", "to",
                              "keep-frames", "on-existing", "low-disk", "estimate"]

    static let usage = "<path> [format=png|png16|h264|hevc10|prores] [size=<w>x<h>|window|window2x|720p|hd|4k] "
        + "[half=on|off] [fps=24|25|30|60] [samples=8|12|16|32|64|128|256|512] [adaptive=on|off] "
        + "[from=<seconds>] [to=<seconds>] [keep-frames=on|off] [on-existing=resume|restart|replace] [low-disk=allow]"

    init(path: String) { self.path = path }

    init(parsing text: String) throws {
        var rest = text.trimmingCharacters(in: .whitespaces)
        var options: [(name: String, value: String)] = []
        while let space = rest.lastIndex(where: \.isWhitespace),
              let option = Self.option(String(rest[rest.index(after: space)...])) {
            options.insert(option, at: 0)
            rest = String(rest[..<space]).trimmingCharacters(in: .whitespaces)
        }
        if rest.count >= 2, let first = rest.first, first == rest.last, first == "\"" || first == "'" {
            rest = String(rest.dropFirst().dropLast())
        }
        // No path at all: the first word was an option (a real path arrives absolute, from
        // `scripts/control.sh`, and so never looks like one).
        guard !rest.isEmpty, Self.option(rest) == nil else {
            throw VideoRenderPlan.Refusal(description: "no path given: \(Self.usage)")
        }
        path = rest
        var seen = Set<String>()
        for (name, value) in options {
            guard seen.insert(name).inserted else {
                throw VideoRenderPlan.Refusal(description: "'\(name)' is given twice")
            }
            try set(name, to: value)
        }
        if let end = settings.end, end <= settings.start {
            throw VideoRenderPlan.Refusal(description: "'to' must be later than 'from'")
        }
        if seen.contains("keep-frames"), !settings.format.isMovie {
            throw VideoRenderPlan.Refusal(description: "keep-frames is for a movie format: a PNG sequence is its frames")
        }
    }

    /// `name=value`, the name in lower-case letters and dashes; nil for any other word, which
    /// then belongs to the path.
    private static func option(_ word: String) -> (name: String, value: String)? {
        guard let equals = word.firstIndex(of: "="), equals != word.startIndex else { return nil }
        let name = String(word[..<equals]), value = String(word[word.index(after: equals)...])
        guard !value.isEmpty, name.allSatisfy({ ("a"..."z").contains($0) || $0 == "-" }) else { return nil }
        return (name, value)
    }

    private mutating func set(_ name: String, to value: String) throws {
        func refuse(_ choices: String) -> VideoRenderPlan.Refusal {
            VideoRenderPlan.Refusal(description: "'\(name)=\(value)' isn't one of \(name)=\(choices)")
        }
        func onOff() throws -> Bool {
            switch value {
            case "on": return true
            case "off": return false
            default: throw refuse("on|off")
            }
        }
        func choice(_ choices: [Int]) throws -> Int {
            guard let number = Int(value), choices.contains(number) else {
                throw refuse(choices.map(String.init).joined(separator: "|"))
            }
            return number
        }
        func seconds() throws -> Double {
            guard let number = Double(value), number.isFinite, number >= 0 else { throw refuse("<seconds, 0 or more>") }
            return number
        }
        switch name {
        case "format":
            guard let format = VideoRenderSettings.Format(rawValue: value) else {
                throw refuse(VideoRenderSettings.Format.allCases.map(\.rawValue).joined(separator: "|"))
            }
            settings.format = format
        case "size":
            guard let size = Self.size(value, into: &settings) else { throw refuse("<w>x<h>|window|window2x|720p|hd|4k") }
            settings.size = size
        case "half": settings.halfSize = try onOff()
        case "fps": settings.frameRate = try choice(VideoRenderSettings.frameRateChoices)
        case "samples": settings.samples = try choice(VideoRenderSettings.sampleChoices)
        case "adaptive": settings.adaptiveSampling = try onOff()
        case "from": settings.start = try seconds()
        case "to": settings.end = try seconds()
        case "keep-frames": settings.keepFrames = try onOff()
        case "on-existing":
            guard let answer = VideoRenderPlan.OnExisting(rawValue: value) else {
                throw refuse(VideoRenderPlan.OnExisting.allCases.map(\.rawValue).joined(separator: "|"))
            }
            onExisting = answer
        case "low-disk":
            guard value == "allow" else { throw refuse("allow") }
            allowsLowDisk = true
        case "estimate": wantsEstimate = try onOff()
        default:
            throw VideoRenderPlan.Refusal(description: "unknown option '\(name)' (options: \(Self.optionNames.joined(separator: ", ")))")
        }
    }

    /// A size by name, as the dialog lists them with no aspect lock (whatever the lock is, so
    /// the same line always means the same video), or `<w>x<h>` (the dialog's Custom), each side
    /// within `FinalRenderSettings.sideRange`.
    private static func size(_ value: String, into settings: inout VideoRenderSettings) -> FinalRenderSettings.Size? {
        switch value {
        case "window": return .window(scale: 1)
        case "window2x": return .window(scale: 2)
        default: break
        }
        let named = ExportSizes(lock: AspectLock(), for: .video).inShape.first { choice in
            if case .fixed(_, _, let name) = choice { return name.lowercased() == value }
            return false
        }
        if let named { return named }
        let sides = value.split(separator: "x", omittingEmptySubsequences: false).map { Int($0) }
        guard sides.count == 2, let width = sides[0], let height = sides[1],
              FinalRenderSettings.sideRange.contains(width), FinalRenderSettings.sideRange.contains(height) else { return nil }
        settings.customWidth = width
        settings.customHeight = height
        return .custom
    }
}
