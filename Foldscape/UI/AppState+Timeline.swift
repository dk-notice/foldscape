import AppKit

/// Moving the timeline's cursor (step 12d). The cursor is a viewing choice: none of this is
/// saved or undone. The undoable key edits are in `AppState` beside the other edits.
extension AppState {
    /// The key before the cursor, or the start.
    func goToPreviousKey() { currentTime = timeline.previousKeyTime(before: currentTime) }

    /// The key after the cursor, or the end.
    func goToNextKey() { currentTime = timeline.nextKeyTime(after: currentTime) }

    func goToStart() { currentTime = 0 }

    /// The selected key: the selected lane's key at the cursor, or else the All keys row's. The
    /// strip's key controls and Delete Key act on it.
    var keyAtCursor: Timeline.Moment? {
        let tracks = selectedKeyLane.tracks
        return timeline.momentIndex(at: currentTime, in: tracks).map { timeline.moments(in: tracks)[$0] }
    }

    /// `selectedLane` while it is shown and has a key at the cursor; nil (the All keys row)
    /// otherwise, so folding the lanes away never leaves a hidden row's key selected.
    var selectedKeyLane: Lane? {
        guard showsLanes, let lane = selectedLane,
              timeline.momentIndex(at: currentTime, in: lane.tracks) != nil else { return nil }
        return lane
    }
}

extension Optional where Wrapped == Lane {
    /// A lane's tracks, or every track for nil (the All keys row).
    var tracks: [Track.Name] { self?.tracks ?? Track.Name.allCases }
}

extension Lane {
    /// On screen: the lane's label and undo names.
    var title: String {
        switch self {
        case .camera: "Camera"
        case .shape: "Shape"
        case .surface: "Surface"
        case .light: "Light"
        case .look: "Look"
        }
    }

    /// What its keys hold, for tooltips.
    var contents: String {
        switch self {
        case .camera: "the camera"
        case .shape: "the shape and its placement"
        case .surface: "color and finish"
        case .light: "the sun, extra lights, sky, fog and ground"
        case .look: "lens and post"
        }
    }
}

// MARK: Playback

extension AppState {
    var isPlaying: Bool { playback != nil }
    /// Something to play, and no final render running: it pauses whenever the window previews,
    /// and playing previews non-stop.
    var canPlay: Bool { !timeline.isEmpty && !isRendering }

    /// The time on the timeline at `date`: the cursor when paused; while playing, the clock's
    /// time since Play, wrapping round at the end when looping and stopping there otherwise.
    func time(at date: Date) -> Double {
        playback?.time(at: date, length: timeline.length, loops: loops) ?? currentTime
    }

    /// Turning Loop on or off while playing carries on from the same picture.
    func setLoops(_ loops: Bool) {
        let wasPlaying = isPlaying
        pause()
        self.loops = loops
        if wasPlaying { play() }
    }

    func togglePlayback() {
        if isPlaying { pause() } else { play() }
    }

    /// Plays from the cursor; from the start if the cursor is at the end.
    func play() {
        guard canPlay, !isPlaying else { return }
        FileMenu.endTyping()  // a box being typed in sends its value first
        if currentTime >= timeline.length - Timeline.minimumGap { currentTime = 0 }
        let run = Playback(startTime: currentTime, startDate: .now)
        playback = run
        guard !loops else { return }
        // Stop at the end. Only this run: a pause and a new Play make a different one.
        let remaining = timeline.length - currentTime
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard let self, self.playback == run else { return }
            self.playback = nil
            self.currentTime = self.timeline.length
        }
    }

    /// Stops where the picture is: the cursor lands on the time shown.
    func pause() {
        guard isPlaying else { return }
        let time = time(at: .now)
        playback = nil
        currentTime = time
    }
}
