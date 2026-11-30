import AppKit

/// Moving the timeline's cursor (step 12d). The cursor is a viewing choice: none of this is
/// saved or undone. The undoable key edits are in `AppState` beside the other edits.
extension AppState {
    /// The key before the cursor, or the start.
    func goToPreviousKey() {
        currentTime = timeline.keys.last { $0.time < currentTime - Timeline.minimumGap / 2 }?.time ?? 0
    }

    /// The key after the cursor, or the end.
    func goToNextKey() {
        currentTime = timeline.keys.first { $0.time > currentTime + Timeline.minimumGap / 2 }?.time ?? timeline.length
    }

    func goToStart() { currentTime = 0 }

    /// The key at the cursor, for the strip and menus.
    var keyAtCursor: Timeline.Key? { keyIndexAtCursor.map { timeline.keys[$0] } }
}

// MARK: Playback

/// A run of playback: the cursor's time when it started and the moment it did. The time shown
/// is worked out from the clock whenever something asks (the renderer each frame, the cursor's
/// `TimelineView`), so nothing updates 60 times a second and a slow frame simply skips ahead:
/// the picture keeps to real time.
struct Playback: Equatable {
    var startTime: Double
    var startDate: Date
}

extension AppState {
    var isPlaying: Bool { playback != nil }
    /// Something to play, and no final render running: it pauses whenever the window previews,
    /// and playing previews non-stop.
    var canPlay: Bool { !timeline.isEmpty && finalRender == nil }

    /// The time on the timeline at `date`: the cursor when paused; while playing, the clock's
    /// time since Play, wrapping round at the end when looping and stopping there otherwise.
    func time(at date: Date) -> Double {
        guard let playback else { return currentTime }
        let time = playback.startTime + date.timeIntervalSince(playback.startDate)
        if loops { return time.truncatingRemainder(dividingBy: timeline.length) }
        return min(time, timeline.length)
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
        NSApp.keyWindow?.makeFirstResponder(nil)  // a box being typed in sends its value first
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
