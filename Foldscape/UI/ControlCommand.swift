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
        case main, sheet, alert
    }

    /// Where `go` moves the cursor.
    enum GoTarget: String {
        case start, end, prev, next
    }

    // Inspection & capture
    case help
    case state
    case windowID(WindowTarget)
    case windowSize(width: Int?, height: Int?)
    case waitSamples(count: Int?, timeoutSeconds: Double)
    case capture(path: String)
    case render(path: String, width: Int, height: Int, samples: Int, adaptive: Bool)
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
    case meter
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
    case tab(InspectorTab)
    case inspector(Bool)
    case inspectorWidth(Int)
    case browser(Bool, tab: StudioBrowserTab?)
    case pins(Bool)
    case mixer(Bool, amount: Double?)
    /// Shows or hides the mixer's Tracks line, and sets the weights named (0…1 each).
    case mixerTracks(Bool, weights: [Track.Name: Double])
    case timeline(Bool)
    case mixerB(presetName: String)
    case shuffleB
    case addKey
    case duplicateKey
    case timelineInfo
    case keys(KeyRow?)
    case keyShow(KeyReference, paths: [String])
    case keySelect(KeyReference)
    case keyEdit(KeyEdit)
    case evaluate(time: Double, paths: [String])
    case video(VideoCommand)
    case length(Double?)
    case getTime
    case play
    case pause
    case loop(Bool)
    case cameraPath(Timeline.CameraPath)
    case go(GoTarget, track: Track.Name?)
    case lane(open: Bool, Lane)
    case zoom(RulerZoomStep)
    case preview(commit: Bool)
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
    case move(MoveTarget)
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

    // Menu bar, alerts/dialogs, and on-screen notices (step 65c-2)
    case menus(filter: String?)
    case menu(path: String)
    case alert
    case answer(button: String, text: String?)
    case notice(clear: Bool)
    case eyedropper(EyedropperCommand)
    /// A click in the picture with one of the picked light's tools (step 82): `x` and `y` are
    /// a point of the picture, 0…1 across and down.
    case lightClick(tool: LightClickTool, x: Double, y: Double)

    /// The gradient ramp's histogram, eyedropper and band highlight (step 70b-2), so a program
    /// can check them: `x` and `y` are a point of the picture, 0…1 across and down.
    enum EyedropperCommand: Equatable, Sendable {
        /// What the eyedropper's pointer would show there.
        case at(x: Double, y: Double)
        /// The eyedropper's click there (`forcingNew`: Shift-click).
        case pick(x: Double, y: Double, forcingNew: Bool)
        /// Lights up a stop's part of the fractal, as resting the pointer on its pin does; nil: off.
        case highlight(stop: Int?)
        case histogram
        /// The Material Mask's band bar (step 70e-2): the value its pattern has at a point,
        /// the mask eyedropper's click there, and the bar's histogram.
        case maskAt(x: Double, y: Double)
        case maskPick(x: Double, y: Double)
        case maskHistogram
    }

    /// Rendering a video to a path (step 65g; `AppState+ControlVideo`).
    enum VideoCommand: Equatable, Sendable {
        /// What `start` would do with this request, and why it wouldn't start; renders nothing
        /// but, when asked for the estimate, the short trial.
        case check(VideoRequest)
        case start(VideoRequest)
        case status
        /// Until the video under way ends; `timeoutSeconds` nil waits as long as it takes.
        case wait(timeoutSeconds: Double?)
        /// After the frame under way, or `now`: at once, dropping that frame.
        case stop(now: Bool)
    }

    /// What `set` gives a control: on or off for a checkbox or switch, one number for a slider
    /// row, three (red, green, blue in linear light) for a color.
    enum ControlValue: Equatable, Sendable {
        case isOn(Bool)
        case number(Double)
        case colour(SIMD3<Double>)
    }

    static let defaultWaitTimeoutSeconds: Double = 60
    static let waitTimeoutRange: ClosedRange<Double> = 1...600
    /// A video may take hours: `video wait`'s own limit is a day.
    static let videoWaitTimeoutRange: ClosedRange<Double> = 1...86400
    static let sampleTargetRange: ClosedRange<Int> = 1...16384
    static let windowWidthRange: ClosedRange<Int> = 400...4096
    static let windowHeightRange: ClosedRange<Int> = 300...4096

    static let helpText = """
    commands:
      help
      state
      window-id [main|sheet|alert]
      window-size [<width> <height>]
      inspector-width <280..420>
      wait-samples [<n> [<timeout-s>]]
      capture <path>
      render <path.png> <width> <height> <samples> [adaptive|uniform]
      quit
      presets
      preset <name>
      open <path>
      save <path>
      camera [<yaw> <pitch> <dist> [<x> <y> <z>]]
      reset-camera
      frame
      get-out
      meter
      probe-center
      eyedropper at <x 0..1> <y 0..1>
      eyedropper pick <x 0..1> <y 0..1> [new]
      eyedropper highlight <stop number>|off
      eyedropper histogram
      eyedropper mask at <x 0..1> <y 0..1>
      eyedropper mask pick <x 0..1> <y 0..1>
      eyedropper mask histogram
      light-click aim|place|highlight <x 0..1> <y 0..1>
      patch <json>
      mutate shape|surface|colors|finish|light [gentle|medium|wild]
      variations open [shape|surface|colors|finish|light]
      variations close
      pin
      undo
      redo
      mode explore|edit|animate
      appearance darkroom|system
      tab fractal|transform|color|surface|light|world|camera|post
      inspector on|off
      browser on|off [presets|forms|vary]
      pins on|off
      mixer on|off [<0..1>]
      mixer-tracks on|off [shape|surface|lights|sky=<0..1> ...]
      timeline on|off
      timeline info
      keys [<row>]
      key show <key> [<path> ...]
      key select <key>
      key add <row>@<seconds> [<json>]
      key set <key> <json>
      key move <key> <seconds>
      key copy <key> <seconds>
      key delete <key>
      key clear <row>
      key ease <key> steady|ease|hold
      key turns <key> <whole turns -20..20>
      key handle <key> in|out <dx 0..1> <dy 0..1>
      key handle <key> reset
      eval <seconds> [<path> ...]
      length [<seconds>]
      play
      pause
      loop on|off
      camera-path smooth|straight
      go start|end|prev|next [<track>]
      lane open|close shape|light|look
      zoom in|out|fit
      preview commit|discard
      video check <path> [<option>=<value> ...] [estimate=on]
      video start <path> [<option>=<value> ...]
      video status
      video wait [<timeout-s>]
      video stop [now]
      mixer-b <preset>
      shuffle-b
      key add
      key duplicate
      quick-loop turntable|unfold4d|colorflow|pingpong
      close-loop
      stretch-keys
      time [<seconds>]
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
      view shaded|normals|steps|depth|distance|albedo|motion|mask
      samples 16|32|64|128|256|512|1024
      denoise on|off
      hdr on|off
      controls
      press <control>
      set <control> = on|off | <number> | <red> <green> <blue>
      choose <control> = <item>
      menus [<Menu [> Submenu]>]
      menu <Menu > Item>
      alert
      answer <button> [= <text>]
      notice [clear]
    a <control> is a name from 'controls': "Scale", or "Fog/Reset" where several share one
    a <row> is a track (camera placement shape surface lights sky lens post), lane:<lane>
      (camera shape surface light look) or all
    a <key> is <row>@<seconds> (shape@3, lane:light@0, all@6) or id:<start of its id> (from 'keys')
    a <path> names a value as a scene file does: fractal.scale, lighting.lights[0].brightness
    a <json> is a partial edit as 'patch' takes it, of the key's own values: {"fractal":{"scale":2.5}}
    timeline info, keys, key show, eval and every key edit above reply with JSON
      (key add and key duplicate alone, at the cursor, reply with one line)
    a video's <path> is a folder for a PNG sequence, or a .mp4 (.mov for prores) file for a movie;
      its options, each with the Render Video dialog's default when left out:
      format=png|png16|h264|hevc10|prores  size=<w>x<h>|window|window2x|720p|hd|4k  half=on|off
      fps=24|25|30|60  samples=8|12|16|32|64|128|256|512  adaptive=on|off  from=<seconds>  to=<seconds>
      keep-frames=on|off  on-existing=resume|restart|replace  low-disk=allow
    video check, start, status and wait reply with JSON
    """

    /// The verbs that take no argument.
    private static let plainVerbs: [String: ControlCommand] = [
        "help": .help, "state": .state, "quit": .quit,
        "presets": .presets, "reset-camera": .resetCamera, "frame": .frame,
        "get-out": .getOut, "meter": .meter, "probe-center": .probeCenter, "pin": .pin,
        "undo": .undo, "redo": .redo, "controls": .controls, "alert": .alert,
        "shuffle-b": .shuffleB, "close-loop": .closeLoop, "stretch-keys": .stretchKeys,
        "smooth-tangents": .smoothTangents, "init-keys": .initKeys,
        "play": .play, "pause": .pause,
    ]

    /// The verbs that take exactly `on` or `off`.
    private static let onOffVerbs: [String: @Sendable (Bool) -> ControlCommand] = [
        "inspector": ControlCommand.inspector, "pins": ControlCommand.pins, "loop": ControlCommand.loop,
        "auto-key": ControlCommand.autoKey, "custom-camera": ControlCommand.customCamera, "empty-lanes": ControlCommand.emptyLanes,
        "lanes": ControlCommand.lanes, "quality": ControlCommand.quality, "shortcuts": ControlCommand.shortcuts,
        "clean-canvas": ControlCommand.cleanCanvas, "history": ControlCommand.history, "denoise": ControlCommand.denoise,
        "hdr": ControlCommand.hdr,
    ]

    /// The verbs that take the rest of the line as one argument, spaces and all (a path or a
    /// name), with what the usage line calls it.
    private static let restOfLineVerbs: [String: (argument: String, command: @Sendable (String) -> ControlCommand)] = [
        "capture": ("<path>", ControlCommand.capture(path:)), "preset": ("<name>", ControlCommand.preset(name:)),
        "open": ("<path>", ControlCommand.open(path:)), "save": ("<path>", ControlCommand.save(path:)),
        "press": ("<control>", ControlCommand.press(name:)), "mixer-b": ("<preset>", ControlCommand.mixerB(presetName:)),
    ]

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

        if let command = plainVerbs[verb] {
            guard words.isEmpty else { return .failure(ControlError("usage: \(verb)")) }
            return .success(command)
        }
        if let command = onOffVerbs[verb] {
            guard words.count == 1, let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: \(verb) on|off"))
            }
            return .success(command(on))
        }
        if let (argument, command) = restOfLineVerbs[verb] {
            guard let text = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: \(verb) \(argument)"))
            }
            return .success(command(text))
        }

        switch verb {
        case "window-id":
            if words.isEmpty { return .success(.windowID(.main)) }
            guard words.count == 1, let target = WindowTarget(rawValue: words[0]) else {
                return .failure(ControlError("usage: window-id [main|sheet|alert]"))
            }
            return .success(.windowID(target))

        case "window-size":
            if words.isEmpty { return .success(.windowSize(width: nil, height: nil)) }
            guard words.count == 2, let width = Int(words[0]), let height = Int(words[1]),
                  windowWidthRange.contains(width), windowHeightRange.contains(height) else {
                return .failure(ControlError("usage: window-size [<width 400..4096> <height 300..4096>]"))
            }
            return .success(.windowSize(width: width, height: height))

        case "inspector-width":
            let range = Inspector.widthRange
            guard words.count == 1, let width = Int(words[0]), range.contains(CGFloat(width)) else {
                return .failure(ControlError("usage: inspector-width <\(Int(range.lowerBound))..\(Int(range.upperBound))>"))
            }
            return .success(.inspectorWidth(width))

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

        case "render":
            return parseRender(remainder)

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

        case "patch":
            // The JSON is taken whole, quotes and spaces included: it is not a path or a name.
            guard !remainder.isEmpty else {
                return .failure(ControlError("usage: patch <json>, like patch {\"material\":{\"roughness\":0.2}}"))
            }
            return .success(.patch(json: remainder))

        case "mutate":
            guard (1...2).contains(words.count), let scope = Mutation.Scope(rawValue: words[0]) else {
                return .failure(ControlError("usage: mutate shape|surface|colors|finish|light [gentle|medium|wild]"))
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
                return .failure(ControlError("usage: variations open|close [shape|surface|colors|finish|light]"))
            }
            switch words[0] {
            case "open":
                var scope: Mutation.Scope?
                if words.count == 2 {
                    guard let parsed = Mutation.Scope(rawValue: words[1]) else {
                        return .failure(ControlError("variations scope must be shape, surface, colors, finish, or light"))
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
                return .failure(ControlError("usage: variations open|close [shape|surface|colors|finish|light]"))
            }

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

        case "menus":
            if remainder.isEmpty { return .success(.menus(filter: nil)) }
            guard let filter = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: menus [<Menu [> Submenu]>]"))
            }
            return .success(.menus(filter: filter))

        case "menu":
            guard let path = parseTrailingArgument(remainder), path.contains(">") else {
                return .failure(ControlError("usage: menu <Menu > Item>"))
            }
            return .success(.menu(path: path))

        case "answer":
            if remainder.contains("=") {
                guard let (button, text) = splitAtEquals(remainder) else {
                    return .failure(ControlError("usage: answer <button> [= <text>]"))
                }
                return .success(.answer(button: button, text: text))
            }
            guard let button = parseTrailingArgument(remainder) else {
                return .failure(ControlError("usage: answer <button> [= <text>]"))
            }
            return .success(.answer(button: button, text: nil))

        case "light-click":
            guard words.count == 3, let tool = LightClickTool(rawValue: words[0]),
                  let x = Double(words[1]), let y = Double(words[2]),
                  (0...1).contains(x), (0...1).contains(y) else {
                return .failure(ControlError("usage: light-click aim|place|highlight <x 0..1> <y 0..1>"))
            }
            return .success(.lightClick(tool: tool, x: x, y: y))

        case "eyedropper":
            let usage = ControlError(
                "usage: eyedropper at <x 0..1> <y 0..1>, eyedropper pick <x 0..1> <y 0..1> [new], "
                    + "eyedropper highlight <stop number>|off, eyedropper histogram, "
                    + "eyedropper mask at <x 0..1> <y 0..1>, eyedropper mask pick <x 0..1> <y 0..1>, "
                    + "eyedropper mask histogram")
            // The same three for the Material Mask's band bar, one word further in.
            let forMask = words.first == "mask"
            let words = forMask ? Array(words.dropFirst()) : words
            func point() -> (x: Double, y: Double)? {
                guard words.count >= 3, let x = Double(words[1]), let y = Double(words[2]),
                      (0...1).contains(x), (0...1).contains(y) else { return nil }
                return (x, y)
            }
            if forMask {
                switch words.first {
                case "at":
                    guard words.count == 3, let at = point() else { return .failure(usage) }
                    return .success(.eyedropper(.maskAt(x: at.x, y: at.y)))
                case "pick":
                    guard words.count == 3, let at = point() else { return .failure(usage) }
                    return .success(.eyedropper(.maskPick(x: at.x, y: at.y)))
                case "histogram":
                    guard words.count == 1 else { return .failure(usage) }
                    return .success(.eyedropper(.maskHistogram))
                default:
                    return .failure(usage)
                }
            }
            switch words.first {
            case "at":
                guard words.count == 3, let at = point() else { return .failure(usage) }
                return .success(.eyedropper(.at(x: at.x, y: at.y)))
            case "pick":
                guard words.count == 3 || (words.count == 4 && words[3] == "new"), let at = point() else {
                    return .failure(usage)
                }
                return .success(.eyedropper(.pick(x: at.x, y: at.y, forcingNew: words.count == 4)))
            case "highlight":
                guard words.count == 2 else { return .failure(usage) }
                if words[1] == "off" { return .success(.eyedropper(.highlight(stop: nil))) }
                guard let number = Int(words[1]), Material.gradientCountRange.contains(max(number, 2)), number >= 1 else {
                    return .failure(usage)
                }
                return .success(.eyedropper(.highlight(stop: number - 1)))
            case "histogram":
                guard words.count == 1 else { return .failure(usage) }
                return .success(.eyedropper(.histogram))
            default:
                return .failure(usage)
            }

        case "notice":
            if words.isEmpty { return .success(.notice(clear: false)) }
            guard words.count == 1, words[0] == "clear" else {
                return .failure(ControlError("usage: notice [clear]"))
            }
            return .success(.notice(clear: true))

        case "tab":
            guard words.count == 1, let tab = InspectorTab(named: words[0]) else {
                return .failure(ControlError("usage: tab fractal|transform|color|surface|light|world|camera|post"))
            }
            return .success(.tab(tab))

        case "browser":
            guard (1...2).contains(words.count), let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: browser on|off [presets|forms|vary]"))
            }
            var tab: StudioBrowserTab?
            if words.count == 2 {
                // "symmetries" is the Forms shelf's older name.
                guard let parsed = words[1] == "symmetries" ? .forms : StudioBrowserTab(rawValue: words[1]) else {
                    return .failure(ControlError("browser tab must be presets, forms, or vary"))
                }
                tab = parsed
            }
            return .success(.browser(on, tab: tab))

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

        case "mixer-tracks":
            let usage = "usage: mixer-tracks on|off [shape|surface|lights|sky=<0..1> ...]"
            guard let first = words.first, let on = parseOnOff(first) else {
                return .failure(ControlError(usage))
            }
            var weights: [Track.Name: Double] = [:]
            for word in words.dropFirst() {
                let parts = word.split(separator: "=", omittingEmptySubsequences: false)
                guard parts.count == 2, let track = Track.Name(rawValue: String(parts[0])),
                      Mixer.Channel.tracks.contains(track) else {
                    return .failure(ControlError(usage))
                }
                guard let weight = parseFiniteDouble(String(parts[1])), Mixer.Weights.range.contains(weight) else {
                    return .failure(ControlError("a mixer weight must be between 0 and 1"))
                }
                guard weights.updateValue(weight, forKey: track) == nil else {
                    return .failure(ControlError("mixer-tracks names \(track.rawValue) twice"))
                }
            }
            return .success(.mixerTracks(on, weights: weights))

        case "timeline":
            guard words.count == 1 else {
                return .failure(ControlError("usage: timeline on|off|info"))
            }
            if words[0] == "info" { return .success(.timelineInfo) }
            guard let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: timeline on|off|info"))
            }
            return .success(.timeline(on))

        case "keys":
            if words.isEmpty { return .success(.keys(nil)) }
            guard words.count == 1, let row = KeyRow(referenceName: words[0]) else {
                return .failure(ControlError("usage: keys [\(KeyRow.referenceNames)]"))
            }
            return .success(.keys(row))

        case "key":
            return parseKey(remainder)

        case "video":
            return parseVideo(remainder)

        case "eval":
            guard let first = words.first, let seconds = parseFiniteDouble(first), seconds >= 0 else {
                return .failure(ControlError("usage: eval <seconds> [<path> ...]"))
            }
            return .success(.evaluate(time: seconds, paths: Array(words.dropFirst())))

        case "length":
            if words.isEmpty { return .success(.length(nil)) }
            let range = Timeline.lengthRange
            guard words.count == 1, let seconds = parseFiniteDouble(words[0]), range.contains(seconds) else {
                return .failure(ControlError(
                    "usage: length [<seconds \(Int(range.lowerBound))..\(Int(range.upperBound))>]"
                ))
            }
            return .success(.length(seconds))

        case "camera-path":
            guard words.count == 1, let path = Timeline.CameraPath(rawValue: words[0]) else {
                return .failure(ControlError("usage: camera-path smooth|straight"))
            }
            return .success(.cameraPath(path))

        case "go":
            let usage = ControlError(
                "usage: go start|end|prev|next [\(Track.Name.allCases.map(\.rawValue).joined(separator: "|"))]"
            )
            guard (1...2).contains(words.count), let target = GoTarget(rawValue: words[0]) else {
                return .failure(usage)
            }
            guard words.count == 2 else { return .success(.go(target, track: nil)) }
            // Only a jump from key to key can keep to one track.
            guard target == .prev || target == .next, let track = Track.Name(rawValue: words[1]) else {
                return .failure(usage)
            }
            return .success(.go(target, track: track))

        case "lane":
            let opening = Lane.allCases.filter(\.opens).map(\.rawValue).joined(separator: "|")
            guard words.count == 2, words[0] == "open" || words[0] == "close",
                  let lane = Lane(rawValue: words[1]), lane.opens else {
                return .failure(ControlError("usage: lane open|close \(opening)"))
            }
            return .success(.lane(open: words[0] == "open", lane))

        case "zoom":
            guard words.count == 1, let step = RulerZoomStep(rawValue: words[0]) else {
                return .failure(ControlError("usage: zoom in|out|fit"))
            }
            return .success(.zoom(step))

        case "preview":
            guard words.count == 1, words[0] == "commit" || words[0] == "discard" else {
                return .failure(ControlError("usage: preview commit|discard"))
            }
            return .success(.preview(commit: words[0] == "commit"))

        case "quick-loop":
            guard words.count == 1, let loop = parseQuickLoop(words[0]) else {
                return .failure(ControlError("usage: quick-loop turntable|unfold4d|colorflow|pingpong"))
            }
            return .success(.quickLoop(loop))

        case "time":
            if words.isEmpty { return .success(.getTime) }
            guard words.count == 1, let seconds = parseFiniteDouble(words[0]), seconds >= 0 else {
                return .failure(ControlError("usage: time [<seconds>]"))
            }
            return .success(.time(seconds))

        case "curves":
            guard (1...2).contains(words.count), let on = parseOnOff(words[0]) else {
                return .failure(ControlError("usage: curves on|off [<parameter-id>]"))
            }
            let parameterID = words.count == 2 ? words[1] : nil
            return .success(.curves(on, parameterID: parameterID))

        case "move":
            guard words.count == 1, let mode = MoveTarget(rawValue: words[0]) else {
                return .failure(ControlError("usage: move camera|light|fractal"))
            }
            return .success(.move(mode))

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
                return .failure(ControlError("usage: view shaded|normals|steps|depth|distance|albedo|motion|mask"))
            }
            return .success(.view(debugView))

        case "samples":
            guard words.count == 1, let count = Int(words[0]), ViewportState.sampleTargetChoices.contains(count) else {
                return .failure(ControlError("usage: samples 16|32|64|128|256|512|1024"))
            }
            return .success(.samples(count))

        default:
            return .failure(ControlError("unknown command '\(verb)' (try 'help')"))
        }
    }

    /// Whether running this command should commit any focused inspector text field first
    /// (`FileMenu.finishEditing()`), matching menu buttons and shortcuts.
    var finishesTextEditing: Bool {
        switch self {
        case .render, .preset, .open, .save, .setCamera, .resetCamera, .frame, .getOut, .meter,
             .probeCenter, .eyedropper, .lightClick, .patch, .mutate, .openVariations, .pin, .undo, .redo, .mixer, .mixerTracks, .mixerB, .shuffleB,
             .addKey, .duplicateKey, .closeLoop, .stretchKeys, .quickLoop, .time,
             .smoothTangents, .initKeys, .historyJump, .controls, .press, .setControl, .choose,
             .menus, .menu,
             // A number being typed belongs to the scene these read, or to the key at the
             // cursor they move away from.
             .timelineInfo, .keys, .keyShow, .keySelect, .keyEdit, .evaluate, .length, .getTime, .play, .pause,
             .go, .preview,
             // A video is rendered from the keys, and a number being typed may be on its way into one.
             .video:
            true
        default:
            false
        }
    }

    // MARK: Parsing helpers

    /// `key …`: the two older forms that act at the cursor (`key add`, `key duplicate`), and
    /// the ones that name their key. A `<json>` is the rest of the line, spaces and all.
    private static func parseKey(_ remainder: String) -> Result<ControlCommand, ControlError> {
        let usage = ControlError(
            "usage: key add|duplicate (at the cursor), key show <key> [<path> ...], key select|delete <key>, "
                + "key add <row>@<seconds> [<json>], key set <key> <json>, key move|copy <key> <seconds>, "
                + "key clear <row>, key ease <key> steady|ease|hold, key turns <key> <whole turns>, "
                + "key handle <key> in|out <dx> <dy>, key handle <key> reset"
        )
        let (action, afterAction) = splitLeadingWord(remainder)
        let (target, rest) = splitLeadingWord(afterAction)
        let words = rest.split(whereSeparator: \.isWhitespace).map(String.init)
        if target.isEmpty {
            switch action {
            case "add": return .success(.addKey)
            case "duplicate": return .success(.duplicateKey)
            default: return .failure(usage)
            }
        }
        if action == "clear" {
            guard words.isEmpty, let row = KeyRow(referenceName: target) else {
                return .failure(ControlError("usage: key clear \(KeyRow.referenceNames)"))
            }
            return .success(.keyEdit(.clear(row)))
        }
        guard ["show", "select", "add", "set", "move", "copy", "delete", "ease", "turns", "handle"].contains(action) else {
            return .failure(usage)
        }
        guard let reference = KeyReference(target) else {
            return .failure(ControlError(
                "'\(target)' doesn't name a key: use <row>@<seconds> (shape@3, lane:light@0, all@6) "
                    + "or id:<start of its id>; a row is \(KeyRow.referenceNames)"
            ))
        }
        switch (action, words.count) {
        case ("show", _): return .success(.keyShow(reference, paths: words))
        case ("select", 0): return .success(.keySelect(reference))
        case ("delete", 0): return .success(.keyEdit(.delete(reference)))
        case ("add", _):
            // A new key has no id yet: only a row and a time can say where it goes.
            guard case .at(let row, let time) = reference else {
                return .failure(ControlError("usage: key add <row>@<seconds> [<json>]"))
            }
            return .success(.keyEdit(.add(row, time: time, patch: rest.isEmpty ? nil : rest)))
        case ("set", 1...):
            return .success(.keyEdit(.set(reference, patch: rest)))
        case ("move", 1), ("copy", 1):
            guard let seconds = parseFiniteDouble(words[0]), seconds >= 0 else {
                return .failure(ControlError("usage: key \(action) <key> <seconds>"))
            }
            return .success(.keyEdit(action == "move" ? .move(reference, to: seconds) : .copy(reference, to: seconds)))
        case ("ease", 1):
            guard let easing = Timeline.Easing(rawValue: words[0]) else {
                return .failure(ControlError("usage: key ease <key> steady|ease|hold"))
            }
            return .success(.keyEdit(.ease(reference, easing)))
        case ("turns", 1):
            guard let turns = Int(words[0]) else {
                return .failure(ControlError("usage: key turns <key> <whole turns, such as 1 or -2>"))
            }
            return .success(.keyEdit(.turns(reference, turns)))
        case ("handle", 1) where words[0] == "reset":
            return .success(.keyEdit(.resetHandles(reference)))
        case ("handle", 3):
            guard let side = KeyEdit.HandleSide(rawValue: words[0]),
                  let dx = parseFiniteDouble(words[1]), let dy = parseFiniteDouble(words[2]) else {
                return .failure(ControlError("usage: key handle <key> in|out <dx> <dy>, or key handle <key> reset"))
            }
            return .success(.keyEdit(.handle(reference, side, CurveHandle(dx: dx, dy: dy))))
        default:
            return .failure(usage)
        }
    }

    /// `video …`: the request's own words are read by `VideoRequest`.
    private static func parseVideo(_ remainder: String) -> Result<ControlCommand, ControlError> {
        let (action, rest) = splitLeadingWord(remainder)
        let words = rest.split(whereSeparator: \.isWhitespace).map(String.init)
        switch (action, words.count) {
        case ("check", 1...), ("start", 1...):
            do {
                let request = try VideoRequest(parsing: rest)
                guard action == "check" || !request.wantsEstimate else {
                    return .failure(ControlError("estimate=on is for 'video check'"))
                }
                return .success(.video(action == "check" ? .check(request) : .start(request)))
            } catch {
                return .failure(ControlError("video \(action): \(error)"))
            }
        case ("check", 0), ("start", 0):
            return .failure(ControlError("usage: video \(action) \(VideoRequest.usage)"))
        case ("status", 0):
            return .success(.video(.status))
        case ("wait", 0):
            return .success(.video(.wait(timeoutSeconds: nil)))
        case ("wait", 1):
            guard let seconds = parseFiniteDouble(words[0]), videoWaitTimeoutRange.contains(seconds) else {
                return .failure(ControlError("usage: video wait [<timeout-s 1..86400>]"))
            }
            return .success(.video(.wait(timeoutSeconds: seconds)))
        case ("stop", 0):
            return .success(.video(.stop(now: false)))
        case ("stop", 1) where words[0] == "now":
            return .success(.video(.stop(now: true)))
        default:
            return .failure(ControlError(
                "usage: video check|start <path> [<option>=<value> ...], video status, video wait [<timeout-s>], video stop [now]"
            ))
        }
    }

    private static func splitLeadingWord(_ text: String) -> (String, String) {
        guard let space = text.firstIndex(where: \.isWhitespace) else {
            return (text, "")
        }
        let verb = String(text[..<space])
        let rest = String(text[space...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return (verb, rest)
    }

    private static func splitTrailingWord(_ text: String) -> (head: String, word: String)? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let space = trimmed.lastIndex(where: \.isWhitespace) else {
            return ("", trimmed)
        }
        let head = String(trimmed[..<space]).trimmingCharacters(in: .whitespacesAndNewlines)
        let word = String(trimmed[trimmed.index(after: space)...])
        return (head, word)
    }

    /// Parses `<path.png> <width> <height> <samples> [adaptive|uniform]` by peeling the trailing
    /// arguments from the right so file paths containing spaces need no quoting.
    private static func parseRender(_ remainder: String) -> Result<ControlCommand, ControlError> {
        let side = FinalRenderSettings.sideRange
        let samplesLimit = FinalRenderSettings.sampleRange
        let usage = ControlError(
            "usage: render <path.png> <width \(side.lowerBound)..\(side.upperBound)> "
                + "<height \(side.lowerBound)..\(side.upperBound)> "
                + "<samples \(samplesLimit.lowerBound)..\(samplesLimit.upperBound)> [adaptive|uniform]"
        )
        var rest = remainder
        var adaptive = true
        if let trailing = splitTrailingWord(rest) {
            if trailing.word == "adaptive" {
                rest = trailing.head
            } else if trailing.word == "uniform" {
                adaptive = false
                rest = trailing.head
            }
        }
        guard let (afterSamples, samplesWord) = splitTrailingWord(rest),
              let (afterHeight, heightWord) = splitTrailingWord(afterSamples),
              let (pathHead, widthWord) = splitTrailingWord(afterHeight),
              let path = parseTrailingArgument(pathHead),
              let width = Int(widthWord),
              let height = Int(heightWord),
              let samples = Int(samplesWord) else {
            return .failure(usage)
        }
        guard side.contains(width), side.contains(height) else {
            return .failure(ControlError(
                "render width and height must be \(side.lowerBound) to \(side.upperBound) pixels"
            ))
        }
        guard samplesLimit.contains(samples) else {
            return .failure(ControlError(
                "render samples must be \(samplesLimit.lowerBound) to \(samplesLimit.upperBound)"
            ))
        }
        return .success(.render(path: path, width: width, height: height, samples: samples, adaptive: adaptive))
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
        case "mask": .mask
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
        case .mask: "mask"
        case .focusProbe: "focus-probe"
        }
    }
}
