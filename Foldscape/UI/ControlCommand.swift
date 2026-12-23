import Foundation
import simd

/// Plain-text error returned over the control channel (`error: <description>`).
nonisolated struct ControlError: Error, Equatable, CustomStringConvertible, Sendable {
    let description: String
    init(_ description: String) { self.description = description }
}

/// One action sent to a running Foldscape window over `--control` (`ControlChannel`).
/// Every mutating command drives `AppState` through the same actions as the UI.
nonisolated enum ControlCommand: Equatable, Sendable {
    enum WindowTarget: String, Equatable, Sendable {
        case main, sheet
    }

    enum Tab: String, CaseIterable, Equatable, Sendable {
        case shape, surface, light, camera
    }

    enum BrowserTab: String, CaseIterable, Equatable, Sendable {
        case presets, forms, vary

        static func parse(_ token: String) -> BrowserTab? {
            if token == "symmetries" { return .forms }
            return BrowserTab(rawValue: token)
        }
    }

    enum MoveMode: String, CaseIterable, Equatable, Sendable {
        case camera, light, fractal
    }

    // Inspection & capture
    case help
    case state
    case windowID(WindowTarget)
    case windowSize(width: Int?, height: Int?)
    case waitSamples(count: Int?, timeoutSeconds: Double)
    case capture(path: String)
    case quit

    // Navigation & studio
    case presets
    case preset(name: String)
    case open(path: String)
    case save(path: String)
    case getCamera
    case setCamera(yaw: Double, pitch: Double, distance: Double, target: SIMD3<Double>?)
    case resetCamera
    case frame
    case getOut
    case probeCenter
    case patch(json: String)
    case mutate(scope: Mutation.Scope, strength: Mutation.Strength?)
    case openVariations(scope: Mutation.Scope?)
    case closeVariations
    case pin
    case undo
    case redo

    // UI, mixer, timeline & viewing controls
    case mode(WorkspaceMode)
    case appearance(WindowAppearance)
    case tab(Tab)
    case inspector(Bool)
    case browser(Bool, tab: BrowserTab?)
    case pins(Bool)
    case mixer(Bool, amount: Double?)
    case timeline(Bool)
    case mixerB(presetName: String)
    case shuffleB
    case addKey
    case duplicateKey
    case closeLoop
    case stretchKeys
    case quickLoop(Timeline.QuickLoop)
    case time(Double)
    case autoKey(Bool)
    case customCamera(Bool)
    case emptyLanes(Bool)
    case lanes(Bool)
    case curves(Bool, parameterID: String?)
    case smoothTangents
    case initKeys
    case move(MoveMode)
    case quality(Bool)
    case shortcuts(Bool)
    case cleanCanvas(Bool)
    case history(Bool)
    case historyJump(Int)
    case previewResolution(PreviewResolution)
    case fpsFloor(PreviewFrameRateFloor)
    case view(DebugView)
    case samples(Int)
    case denoise(Bool)
    case hdr(Bool)

    // The inspector's controls on screen (`ControlRegister`)
    case controls
    case press(name: String)
    case setControl(name: String, value: ControlValue)
    case choose(name: String, item: String)

    /// What `set` gives a control: on or off for a checkbox or switch, one number for a slider
    /// row, three (red, green, blue in linear light) for a color.
    enum ControlValue: Equatable, Sendable {
        case isOn(Bool)
        case number(Double)
        case colour(SIMD3<Double>)
    }

    static let defaultWaitTimeoutSeconds: Double = 60
    static let waitTimeoutRange: ClosedRange<Double> = 1...600
    static let sampleTargetRange: ClosedRange<Int> = 1...16384
    static let windowWidthRange: ClosedRange<Int> = 400...4096
    static let windowHeightRange: ClosedRange<Int> = 300...4096

    static let helpText = """
    commands:
      help
      state
      window-id [main|sheet]
      window-size [<width> <height>]
      wait-samples [<n> [<timeout-s>]]
      capture <path>
      quit
      presets
      preset <name>
      open <path>
      save <path>
      camera [<yaw> <pitch> <dist> [<x> <y> <z>]]
      reset-camera
      frame
      get-out
      probe-center
      patch <json>
      mutate shape|surface|light [gentle|medium|wild]
      variations open [shape|surface|light]
      variations close
      pin
      undo
      redo
      mode explore|edit|animate
      appearance darkroom|system
      tab shape|surface|light|camera
      inspector on|off
      browser on|off [presets|forms|vary]
      pins on|off
      mixer on|off [<0..1>]
      timeline on|off
      mixer-b <preset>
      shuffle-b
      key add
      key duplicate
      quick-loop turntable|unfold4d|colorflow|pingpong
      close-loop
      stretch-keys
      time <seconds>
      auto-key on|off
      custom-camera on|off
      empty-lanes on|off
      lanes on|off
      curves on|off [<parameter-id>]
      smooth-tangents
      init-keys
      move camera|light|fractal
      quality on|off
      shortcuts on|off
      clean-canvas on|off
      history on|off
      history-jump <index>
      preview-res auto|full|720p|540p|360p|180p
      fps-floor 30|60|120
      view shaded|normals|steps|depth|distance|albedo|motion
      samples 16|32|64|128|256|512|1024
      denoise on|off
      hdr on|off
      controls
      press <control>
      set <control> = on|off | <number> | <red> <green> <blue>
      choose <control> = <item>
    a <control> is a name from 'controls': "Scale", or "Fog/Reset" where several share one
    """

    /// Parses one control-channel line into a `ControlCommand` or a readable `ControlError`.
    static func parse(_ line: String) -> Result<ControlCommand, ControlError> {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .failure(ControlError("empty command (try 'help')"))
        }

        // Split the leading command verb from the raw remainder so paths and preset names with
        // spaces work without fragile quoting.
        let (verb, remainder) = splitLeadingWord(trimmed)
        let words = remainder.split(whereSeparator: \.isWhitespace).map(String.init)

        switch verb {
        case "help":
            guard words.isEmpty else { return .failure(ControlError("usage: help")) }
            return .success(.help)

        case "state":
            guard words.isEmpty else { return .failure(ControlError("usage: state")) }
            return .success(.state)

        case "window-id":
            if words.isEmpty { return .success(.windowID(.main)) }
            guard words.count == 1, let target = WindowTarget(rawValue: words[0]) else {
                return .failure(ControlError("usage: window-id [main|sheet]"))
            }
            return .success(.windowID(target))

        case "window-size":
            if words.isEmpty { return .success(.windowSize(width: nil, height: nil)) }
            guard words.count == 2, let width = Int(words[0]), let height = Int(words[1]),
                  windowWidthRange.contains(width), windowHeightRange.contains(height) else {
                return .failure(ControlError("usage: window-size [<width 400..4096> <height 300..4096>]"))
            }
            return .success(.windowSize(width: width, height: height))

        case "wait-samples":
            if words.isEmpty {
                return .success(.waitSamples(count: nil, timeoutSeconds: defaultWaitTimeoutSeconds))
            }
            guard words.count <= 2, let count = Int(words[0]), sampleTargetRange.contains(count) else {
                return .failure(ControlError("usage: wait-samples [<1..16384> [<timeout-s 1..600>]]"))
            }
            var timeout = defaultWaitTimeoutSeconds
            if words.count == 2 {
                guard let seconds = parseFiniteDouble(words[1]), waitTimeoutRange.contains(seconds) else {
                    return .failure(ControlError("wait-samples timeout must be 1 to 600 seconds"))
                }
                timeout = seconds
            }
            return .success(.waitSamples(count: count, timeoutSeconds: timeout))

        case "capture":
            guard let path = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: capture <path>"))
            }
            return .success(.capture(path: path))

        case "quit":
            guard words.isEmpty else { return .failure(ControlError("usage: quit")) }
            return .success(.quit)

        case "presets":
            guard words.isEmpty else { return .failure(ControlError("usage: presets")) }
            return .success(.presets)

        case "preset":
            guard let name = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: preset <name>"))
            }
            return .success(.preset(name: name))

        case "open":
            guard let path = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: open <path>"))
            }
            return .success(.open(path: path))

        case "save":
            guard let path = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: save <path>"))
            }
            return .success(.save(path: path))

        case "camera":
            if words.isEmpty { return .success(.getCamera) }
            guard words.count == 3 || words.count == 6 else {
                return .failure(ControlError("usage: camera [<yaw> <pitch> <dist> [<x> <y> <z>]]"))
            }
            guard let yaw = parseFiniteDouble(words[0]),
                  let pitch = parseFiniteDouble(words[1]),
                  let dist = parseFiniteDouble(words[2]) else {
                return .failure(ControlError("camera arguments must be finite numbers"))
            }
            guard OrbitCamera.pitchRange.contains(pitch) else {
                return .failure(ControlError("camera pitch must be between -89 and 89 degrees"))
            }
            guard dist > 0 else {
                return .failure(ControlError("camera distance must be greater than 0"))
            }
            var target: SIMD3<Double>?
            if words.count == 6 {
                guard let x = parseFiniteDouble(words[3]),
                      let y = parseFiniteDouble(words[4]),
                      let z = parseFiniteDouble(words[5]) else {
                    return .failure(ControlError("camera target coordinates must be finite numbers"))
                }
                target = SIMD3(x, y, z)
            }
            return .success(.setCamera(yaw: yaw, pitch: pitch, distance: dist, target: target))

        case "reset-camera":
            guard words.isEmpty else { return .failure(ControlError("usage: reset-camera")) }
            return .success(.resetCamera)

        case "frame":
            guard words.isEmpty else { return .failure(ControlError("usage: frame")) }
            return .success(.frame)

        case "get-out":
            guard words.isEmpty else { return .failure(ControlError("usage: get-out")) }
            return .success(.getOut)

        case "probe-center":
            guard words.isEmpty else { return .failure(ControlError("usage: probe-center")) }
            return .success(.probeCenter)

        case "patch":
            // The JSON is taken whole, quotes and spaces included: it is not a path or a name.
            guard !remainder.isEmpty else {
                return .failure(ControlError("usage: patch <json>, like patch {\"material\":{\"roughness\":0.2}}"))
            }
            return .success(.patch(json: remainder))

        case "mutate":
            guard (1...2).contains(words.count), let scope = Mutation.Scope(rawValue: words[0]) else {
                return .failure(ControlError("usage: mutate shape|surface|light [gentle|medium|wild]"))
            }
            var strength: Mutation.Strength?
            if words.count == 2 {
                guard let parsed = Mutation.Strength(rawValue: words[1]) else {
                    return .failure(ControlError("mutate strength must be gentle, medium, or wild"))
                }
                strength = parsed
            }
            return .success(.mutate(scope: scope, strength: strength))

        case "variations":
            guard (1...2).contains(words.count) else {
                return .failure(ControlError("usage: variations open|close [shape|surface|light]"))
            }
            switch words[0] {
            case "open":
                var scope: Mutation.Scope?
                if words.count == 2 {
                    guard let parsed = Mutation.Scope(rawValue: words[1]) else {
                        return .failure(ControlError("variations scope must be shape, surface, or light"))
                    }
                    scope = parsed
                }
                return .success(.openVariations(scope: scope))
            case "close":
                guard words.count == 1 else {
                    return .failure(ControlError("usage: variations close"))
                }
                return .success(.closeVariations)
            default:
                return .failure(ControlError("usage: variations open|close [shape|surface|light]"))
            }

        case "pin":
            guard words.isEmpty else { return .failure(ControlError("usage: pin")) }
            return .success(.pin)

        case "undo":
            guard words.isEmpty else { return .failure(ControlError("usage: undo")) }
            return .success(.undo)

        case "redo":
            guard words.isEmpty else { return .failure(ControlError("usage: redo")) }
            return .success(.redo)

        case "mode":
            guard words.count == 1, let mode = WorkspaceMode(rawValue: words[0]) else {
                return .failure(ControlError("usage: mode explore|edit|animate"))
            }
            return .success(.mode(mode))

        case "appearance":
            guard words.count == 1, let appearance = WindowAppearance(rawValue: words[0]) else {
                return .failure(ControlError("usage: appearance darkroom|system"))
            }
            return .success(.appearance(appearance))

        case "controls":
            guard words.isEmpty else { return .failure(ControlError("usage: controls")) }
            return .success(.controls)

        case "press":
            guard let name = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: press <control>"))
            }
            return .success(.press(name: name))

        case "set":
            let usage = ControlError("usage: set <control> = on|off | <number> | <red> <green> <blue>")
            guard let (name, text) = splitAtEquals(remainder) else { return .failure(usage) }
            let values = text.split(whereSeparator: \.isWhitespace).map(String.init)
            if values.count == 1, let on = parseOnOff(values[0]) {
                return .success(.setControl(name: name, value: .isOn(on)))
            }
            let numbers = values.compactMap(parseFiniteDouble)
            guard numbers.count == values.count else { return .failure(usage) }
            switch numbers.count {
            case 1: return .success(.setControl(name: name, value: .number(numbers[0])))
            case 3: return .success(.setControl(name: name, value: .colour(SIMD3(numbers[0], numbers[1], numbers[2]))))
            default: return .failure(usage)
            }

        case "choose":
            guard let (name, item) = splitAtEquals(remainder) else {
                return .failure(ControlError("usage: choose <control> = <item>"))
            }
            return .success(.choose(name: name, item: item))

        case "tab":
            guard words.count == 1, let tab = Tab(rawValue: words[0]) else {
                return .failure(ControlError("usage: tab shape|surface|light|camera"))
            }
            return .success(.tab(tab))

        case "inspector":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: inspector on|off"))
            }
            return .success(.inspector(on))

        case "browser":
            guard (1...2).contains(words.count), let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: browser on|off [presets|forms|vary]"))
            }
            var tab: BrowserTab?
            if words.count == 2 {
                guard let parsed = BrowserTab.parse(words[1]) else {
                    return .failure(ControlError("browser tab must be presets, forms, or vary"))
                }
                tab = parsed
            }
            return .success(.browser(on, tab: tab))

        case "pins":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: pins on|off"))
            }
            return .success(.pins(on))

        case "mixer":
            guard (1...2).contains(words.count), let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: mixer on|off [<0..1>]"))
            }
            var amount: Double?
            if words.count == 2 {
                guard let parsed = parseFiniteDouble(words[1]), Mixer.amountRange.contains(parsed) else {
                    return .failure(ControlError("mixer amount must be between 0 and 1"))
                }
                amount = parsed
            }
            return .success(.mixer(on, amount: amount))

        case "timeline":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: timeline on|off"))
            }
            return .success(.timeline(on))

        case "mixer-b":
            guard let name = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: mixer-b <preset>"))
            }
            return .success(.mixerB(presetName: name))

        case "shuffle-b":
            guard words.isEmpty else { return .failure(ControlError("usage: shuffle-b")) }
            return .success(.shuffleB)

        case "key":
            guard words.count == 1 else {
                return .failure(ControlError("usage: key add|duplicate"))
            }
            switch words[0] {
            case "add": return .success(.addKey)
            case "duplicate": return .success(.duplicateKey)
            default: return .failure(ControlError("usage: key add|duplicate"))
            }

        case "quick-loop":
            guard words.count == 1, let loop = parseQuickLoop(words[0]) else {
                return .failure(ControlError("usage: quick-loop turntable|unfold4d|colorflow|pingpong"))
            }
            return .success(.quickLoop(loop))

        case "close-loop":
            guard words.isEmpty else { return .failure(ControlError("usage: close-loop")) }
            return .success(.closeLoop)

        case "stretch-keys":
            guard words.isEmpty else { return .failure(ControlError("usage: stretch-keys")) }
            return .success(.stretchKeys)

        case "time":
            guard words.count == 1, let seconds = parseFiniteDouble(words[0]), seconds >= 0 else {
                return .failure(ControlError("usage: time <seconds>"))
            }
            return .success(.time(seconds))

        case "auto-key":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: auto-key on|off"))
            }
            return .success(.autoKey(on))

        case "custom-camera":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: custom-camera on|off"))
            }
            return .success(.customCamera(on))

        case "empty-lanes":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: empty-lanes on|off"))
            }
            return .success(.emptyLanes(on))

        case "lanes":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: lanes on|off"))
            }
            return .success(.lanes(on))

        case "curves":
            guard (1...2).contains(words.count), let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: curves on|off [<parameter-id>]"))
            }
            let parameterID = words.count == 2 ? words[1] : nil
            return .success(.curves(on, parameterID: parameterID))

        case "smooth-tangents":
            guard words.isEmpty else { return .failure(ControlError("usage: smooth-tangents")) }
            return .success(.smoothTangents)

        case "init-keys":
            guard words.isEmpty else { return .failure(ControlError("usage: init-keys")) }
            return .success(.initKeys)

        case "move":
            guard words.count == 1, let mode = MoveMode(rawValue: words[0]) else {
                return .failure(ControlError("usage: move camera|light|fractal"))
            }
            return .success(.move(mode))

        case "quality":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: quality on|off"))
            }
            return .success(.quality(on))

        case "shortcuts":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: shortcuts on|off"))
            }
            return .success(.shortcuts(on))

        case "clean-canvas":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: clean-canvas on|off"))
            }
            return .success(.cleanCanvas(on))

        case "history":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: history on|off"))
            }
            return .success(.history(on))

        case "history-jump":
            guard words.count == 1, let index = Int(words[0]), index >= 0 else {
                return .failure(ControlError("usage: history-jump <index>"))
            }
            return .success(.historyJump(index))

        case "preview-res":
            guard words.count == 1, let preset = PreviewResolution(rawValue: words[0]) else {
                return .failure(ControlError("usage: preview-res auto|full|720p|540p|360p|180p"))
            }
            return .success(.previewResolution(preset))

        case "fps-floor":
            guard words.count == 1, let raw = Int(words[0]), let floor = PreviewFrameRateFloor(rawValue: raw) else {
                return .failure(ControlError("usage: fps-floor 30|60|120"))
            }
            return .success(.fpsFloor(floor))

        case "view":
            guard words.count == 1, let debugView = parseDebugView(words[0]) else {
                return .failure(ControlError("usage: view shaded|normals|steps|depth|distance|albedo|motion"))
            }
            return .success(.view(debugView))

        case "samples":
            guard words.count == 1, let count = Int(words[0]), AppState.sampleTargetChoices.contains(count) else {
                return .failure(ControlError("usage: samples 16|32|64|128|256|512|1024"))
            }
            return .success(.samples(count))

        case "denoise":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: denoise on|off"))
            }
            return .success(.denoise(on))

        case "hdr":
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: hdr on|off"))
            }
            return .success(.hdr(on))

        default:
            return .failure(ControlError("unknown command '\(verb)' (try 'help')"))
        }
    }

    /// Whether running this command should commit any focused inspector text field first
    /// (`FileMenu.finishEditing()`), matching menu buttons and shortcuts.
    var finishesTextEditing: Bool {
        switch self {
        case .preset, .open, .save, .setCamera, .resetCamera, .frame, .getOut,
             .probeCenter, .patch, .mutate, .openVariations, .pin, .undo, .redo, .mixer, .mixerB, .shuffleB,
             .addKey, .duplicateKey, .closeLoop, .stretchKeys, .quickLoop, .time,
             .smoothTangents, .initKeys, .historyJump, .controls, .press, .setControl, .choose:
            true
        default:
            false
        }
    }

    // MARK: Parsing helpers

    private static func splitLeadingWord(_ text: String) -> (String, String) {
        guard let space = text.firstIndex(where: \.isWhitespace) else {
            return (text, "")
        }
        let verb = String(text[..<space])
        let rest = String(text[space...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return (verb, rest)
    }

    /// Trims whitespace and optional matching surrounding single or double quotes.
    private static func parseTrailingArgument(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.count >= 2,
           (trimmed.first == "\"" && trimmed.last == "\"") || (trimmed.first == "'" && trimmed.last == "'") {
            let unquoted = String(trimmed.dropFirst().dropLast())
            return unquoted.isEmpty ? nil : unquoted
        }
        return trimmed
    }

    /// "Name = value" as its two halves, each trimmed (and unquoted); nil when either is empty.
    /// The first "=" splits: a menu item may hold one, a control's name doesn't.
    private static func splitAtEquals(_ text: String) -> (String, String)? {
        guard let equals = text.firstIndex(of: "=") else { return nil }
        guard let name = parseTrailingArgument(String(text[..<equals])),
              let value = parseTrailingArgument(String(text[text.index(after: equals)...])) else { return nil }
        return (name, value)
    }

    private static func parseOnOff(_ text: String) -> Bool? {
        switch text {
        case "on": true
        case "off": false
        default: nil
        }
    }

    private static func parseFiniteDouble(_ text: String) -> Double? {
        guard let value = Double(text), value.isFinite else { return nil }
        return value
    }

    private static func parseQuickLoop(_ text: String) -> Timeline.QuickLoop? {
        switch text {
        case "turntable": .turntable360
        case "unfold4d": .unfold4D
        case "colorflow": .colorFlow
        case "pingpong": .mixerPingPong
        default: nil
        }
    }

    private static func parseDebugView(_ text: String) -> DebugView? {
        switch text {
        case "shaded": .shaded
        case "normals": .normals
        case "steps": .steps
        case "depth": .depth
        case "distance": .distance
        case "albedo": .albedo
        case "motion": .motion
        default: nil
        }
    }

    static func debugViewName(_ view: DebugView) -> String {
        switch view {
        case .shaded: "shaded"
        case .normals: "normals"
        case .steps: "steps"
        case .depth: "depth"
        case .distance: "distance"
        case .albedo: "albedo"
        case .motion: "motion"
        case .focusProbe: "focus-probe"
        }
    }
}
