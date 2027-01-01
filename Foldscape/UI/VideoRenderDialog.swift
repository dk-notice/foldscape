import AppKit
import SwiftUI

/// File → Render Video… (⇧⌘R): size, frame rate, samples, which stretch of the timeline and
/// the format, with an estimate of time and disk space. Render asks for a folder (PNG
/// sequence) or a movie file (its frames go in a folder beside it, step 14b), checks what the
/// folder already holds (resume, or replace another video's frames) and the free space, then
/// the render runs while the window stays usable (`AppState+VideoRender`, `VideoRenderStrip`).
struct VideoRenderDialog: View {
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss
    /// The trial render's seconds per pixel per sample (`ExportTrial`): nil until the first
    /// trial is done, then kept while a newer one runs, so the line doesn't flicker.
    @State private var secondsPerPixelSample: Double?
    /// True if the last trial gave no number: the estimate then leaves the time out.
    @State private var trialFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Render Video").font(.headline)
            Form {
                ExportSizePicker(selection: $state.videoRenderSettings.size,
                                 sizes: ExportSizes(lock: state.viewport.aspectLock, for: .video),
                                 window: state.viewport.renderProgress.pixelSize)
                if state.videoRenderSettings.size == .custom {
                    LabeledContent("Width × height") {
                        HStack(spacing: 4) {
                            NumberField(label: "Width", value: side(\.customWidth),
                                        format: .number.precision(.fractionLength(0)))
                            Text("×")
                            NumberField(label: "Height", value: side(\.customHeight),
                                        format: .number.precision(.fractionLength(0)))
                        }
                        .frame(width: 160)
                    }
                }
                Toggle("Draft: half size", isOn: $state.videoRenderSettings.halfSize)
                Picker("Frame rate", selection: $state.videoRenderSettings.frameRate) {
                    ForEach(VideoRenderSettings.frameRateChoices, id: \.self) { Text("\($0) fps").tag($0) }
                }
                Picker("Samples", selection: $state.videoRenderSettings.samples) {
                    ForEach(VideoRenderSettings.sampleChoices, id: \.self) { Text("\($0)").tag($0) }
                }
                Toggle("Adaptive sampling", isOn: $state.videoRenderSettings.adaptiveSampling)
                    .help("Stop shooting samples on clean backdrop and flat areas while keeping full samples on noisy crevices, metals, and out-of-focus edges.")
                LabeledContent("Seconds") {
                    HStack(spacing: 4) {
                        NumberField(label: "From", value: start)
                        Text("to")
                        NumberField(label: "To", value: end)
                    }
                    .frame(width: 160)
                }
                Picker("Format", selection: $state.videoRenderSettings.format) {
                    ForEach(VideoRenderSettings.Format.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .pickerStyle(.radioGroup)
                if state.videoRenderSettings.format.isMovie {
                    Toggle("Keep frames", isOn: $state.videoRenderSettings.keepFrames)
                        .help("Keep the PNG frames beside the movie after it’s saved. Otherwise they’re removed once the movie is checked.")
                }
                Text(note).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(estimate).font(.callout).monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            if let maxSide = tooBigForMovie {
                Text("\(state.videoRenderSettings.format.name)s can be at most \(maxSide) pixels a side: choose a smaller size or another format.")
                    .font(.callout).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Render…") {
                    FileMenu.afterEditing {
                        guard tooBigForMovie == nil else { return }
                        dismiss()
                        if state.videoRenderSettings.format.isMovie { chooseMovieAndRender() } else { chooseFolderAndRender() }
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(tooBigForMovie != nil)
            }
        }
        .padding(20)
        .frame(width: 440)
        // Again when the frames or the shape change; size and samples only scale it.
        .task(id: trial) {
            let cost = await state.videoTrialCost(frames: trial.frames, frameRate: trial.frameRate, aspect: trial.aspect)
            guard !Task.isCancelled else { return }  // a newer trial took over
            secondsPerPixelSample = cost
            trialFailed = cost == nil
        }
        .onAppear { publishDialog() }
        .onChange(of: dialogSummary) { publishDialog() }
        .onDisappear { state.openDialog = nil }
    }

    private var dialogSummary: [String] {
        var lines = [note, estimate]
        if let maxSide = tooBigForMovie {
            lines.append("\(state.videoRenderSettings.format.name)s can be at most \(maxSide) pixels a side: choose a smaller size or another format.")
        }
        return lines
    }

    private func publishDialog() {
        guard state.controlRegister != nil, state.showsVideoRenderDialog else { return }
        let canRender = tooBigForMovie == nil
        state.openDialog = ControlAlert.Dialog(
            title: "Render Video",
            lines: dialogSummary,
            buttons: [
                .init(title: "Cancel", isCancel: true) {
                    state.openDialog = nil
                    dismiss()
                },
                .init(title: "Render…", isDefault: true, isEnabled: canRender) {
                    FileMenu.afterEditing {
                        guard tooBigForMovie == nil else { return }
                        state.openDialog = nil
                        dismiss()
                        if state.videoRenderSettings.format.isMovie { chooseMovieAndRender() } else { chooseFolderAndRender() }
                    }
                },
            ]
        )
    }

    /// What the trial render depends on: which frames it times, and the picture's shape.
    private struct Trial: Equatable {
        let frames: [Int]
        let frameRate: Int
        let aspect: Double
    }

    private var trial: Trial {
        let size = state.videoPixelSize, frames = state.videoFrames
        return Trial(frames: ExportEstimate.trialFrames(frames.range), frameRate: frames.frameRate,
                     aspect: Double(size.x) / Double(max(size.y, 1)))
    }

    private func side(_ keyPath: WritableKeyPath<VideoRenderSettings, Int>) -> Binding<Double> {
        Binding(get: { Double(state.videoRenderSettings[keyPath: keyPath]) },
                set: { state.videoRenderSettings[keyPath: keyPath] = Int($0.rounded()).clamped(to: FinalRenderSettings.sideRange) })
    }

    private var length: Double { state.timeline.length }

    /// The format's size limit when the frame is bigger than its encoder takes, else nil.
    private var tooBigForMovie: Int? {
        state.videoRenderSettings.movieSideLimit(exceededBy: state.videoPixelSize)
    }

    private var start: Binding<Double> {
        Binding(get: { min(state.videoRenderSettings.start, length) },
                set: { state.videoRenderSettings.start = $0.clamped(to: 0...length) })
    }

    /// Typing the timeline's length (or more) means "to the end", which follows the timeline
    /// if it grows later.
    private var end: Binding<Double> {
        Binding(get: { min(state.videoRenderSettings.end ?? length, length) },
                set: { state.videoRenderSettings.end = $0 >= length ? nil : max($0, 0) })
    }

    private var note: String {
        let settings = state.videoRenderSettings
        var lines: [String]
        switch settings.format {
        case .png, .png16:
            lines = ["One PNG per frame in a folder you choose, with the scene inside each, for making a movie in another app."]
        case .h264:
            lines = ["Plays anywhere. Frames are rendered first into a folder beside the movie, then made into the movie."]
        case .hevc10:
            lines = ["10-bit: no banding in smooth gradients; plays on Apple devices and most recent ones. Frames are rendered first into a folder beside the movie."]
        case .prores:
            lines = ["For editing in Final Cut or similar: large files. Frames are rendered first into a folder beside the movie."]
        }
        if settings.isDraft {
            lines.append("Draft: grainy or small, but quick, to check the motion before a long render.")
        }
        return lines.joined(separator: " ")
    }

    /// "1920 × 1080 · 240 frames (8 s at 30 fps) · about 1 h 40 min · up to 1.5 GB of disk", plus
    /// a note if the shape differs from the window's.
    private var estimate: String {
        let settings = state.videoRenderSettings
        let size = state.videoPixelSize, frames = state.videoFrames
        let seconds = Double(frames.count) / Double(frames.frameRate)
        var parts = ["\(size.x) × \(size.y)",
                     "\(frames.count) frames (\(seconds.formatted(.number.precision(.fractionLength(0...2)))) s at \(frames.frameRate) fps)"]
        if let secondsPerPixelSample {
            let prefix = settings.usesAdaptiveSampling ? "up to about " : "about "
            parts.append(prefix + RenderText.duration(ExportEstimate.seconds(
                secondsPerPixelSample: secondsPerPixelSample, pixels: size, samples: settings.samples,
                frames: frames.count, sixteenBit: settings.format.frameFormat != .png,
                movie: settings.format.isMovie, savesAtOnce: VideoRender.savesAtOnce)))
        } else if !trialFailed {
            parts.append("measuring time…")
        }
        parts.append("up to " + RenderText.gigabytes(diskBytes(frames: frames.count)) + " of disk")
        if settings.format.isMovie {
            parts.append("movie about " + RenderText.fileSize(movieBytes(frames: frames.count)))
        }
        let shapeNote = RenderText.shapeNote(size: size, window: state.viewport.renderProgress.pixelSize)
        return parts.joined(separator: " · ") + (shapeNote.map { "\n" + $0 } ?? "")
    }

    private func diskBytes(frames: Int) -> Int64 {
        state.videoRenderSettings.frameBytesOnDisk(pixelSize: state.videoPixelSize, frames: frames)
    }

    private func movieBytes(frames: Int) -> Int64 {
        state.videoRenderSettings.movieBytes(pixelSize: state.videoPixelSize, frames: frames)
    }

    // MARK: Choosing the folder

    private func chooseFolderAndRender() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Render Here"
        panel.message = "Choose or create a folder for the frames. Choose a folder rendered into before to resume."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        render(into: url, movie: nil)
    }

    /// Asks where to save the movie; its frames go in a folder beside it ("… frames").
    private func chooseMovieAndRender() {
        let format = state.videoRenderSettings.format
        let panel = NSSavePanel()
        panel.allowedContentTypes = [format.movieContentType]
        panel.nameFieldStringValue = state.displayName + "." + format.movieExtension
        panel.canCreateDirectories = true
        panel.prompt = "Render"
        panel.message = "The frames are rendered first into a folder beside the movie. Choose a movie rendered before to resume."
        guard panel.runModal() == .OK, let movie = panel.url else { return }
        render(into: VideoFolder.framesFolder(forMovie: movie), movie: movie)
    }

    /// Checks the frames folder (resume, replace, disk space), then starts. What it finds is
    /// `VideoRenderPlan`'s, which the control channel's `video start` reads too.
    private func render(into url: URL, movie: URL?) {
        let plan = VideoRenderPlan(settings: state.videoRenderSettings, pixelSize: state.videoPixelSize,
                                   timeline: state.timeline, live: state.liveScene, folder: url, movie: movie)
        var keepFinished = false
        switch plan.contents {
        case .empty: break
        case .sameVideo:
            guard let keep = askToResume(plan) else { return }
            keepFinished = keep
        case .otherVideo:
            guard confirmReplacing(plan.frames, in: url) else { return }
        }
        if plan.isLowOnDisk(keepFinished: keepFinished), let free = plan.freeBytes,
           !confirmLowDiskSpace(needed: plan.neededBytes(keepFinished: keepFinished), free: free) { return }
        state.startVideoRender(in: url, movie: movie, keepFinished: keepFinished)
    }

    /// True: keep the finished frames; false: render all again; nil: cancel.
    private func askToResume(_ plan: VideoRenderPlan) -> Bool? {
        let done = plan.framesDone, total = plan.frames.count, movie = plan.movie, folder = plan.folder.url
        let alert = NSAlert()
        // Added to either question below when it applies: the Save panel asked only whether to
        // replace the file, not said that the new movie is shorter.
        let shorterMovie = plan.replacesALongerMovie
            ? " The movie will hold only \(plan.stretchText): it replaces “\(movie?.lastPathComponent ?? "")”, which is most likely longer. The folder’s other \(plan.framesOutsideStretch) frames stay, and so do these."
            : ""
        if done == total, movie == nil {
            alert.messageText = "All \(total) frames are already in this folder"
            alert.informativeText = "The folder was last rendered from this timeline with these settings. Render All Again deletes these frames first."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Render All Again")
            return ControlAlert.run(alert) == .alertSecondButtonReturn ? false : nil
        }
        if done == total {
            alert.messageText = "All \(total) frames are already rendered"
            alert.informativeText = "“\(folder.lastPathComponent)” holds this video’s frames, rendered from this timeline with these settings. Make Movie uses them; Render All Again deletes them first." + shorterMovie
            alert.addButton(withTitle: "Make Movie")
        } else {
            alert.messageText = "\(done) of \(total) frames are already in " + (movie == nil ? "this folder" : "“\(folder.lastPathComponent)”")
            alert.informativeText = "The folder was last rendered from this timeline with these settings. Resume renders only the missing frames; Render All Again deletes the finished ones first." + shorterMovie
            alert.addButton(withTitle: "Resume")
        }
        alert.addButton(withTitle: "Render All Again")
        alert.addButton(withTitle: "Cancel")
        switch ControlAlert.run(alert) {
        case .alertFirstButtonReturn: return true
        case .alertSecondButtonReturn: return false
        default: return nil
        }
    }

    private func confirmReplacing(_ frames: VideoFrames, in url: URL) -> Bool {
        let alert = NSAlert()
        alert.messageText = "“\(url.lastPathComponent)” holds a different video"
        alert.informativeText = "Any frames \(frames.range.lowerBound)–\(frames.range.upperBound - 1) there are deleted when the render starts, then rendered anew, and the folder’s \(VideoFolder.sceneFileName) is replaced with this video’s. Frames outside that stretch stay and from now on count as part of this video, so a later Resume keeps them: use an empty folder for a whole new video."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Replace")
        alert.buttons[1].hasDestructiveAction = true
        return ControlAlert.run(alert) == .alertSecondButtonReturn
    }

    private func confirmLowDiskSpace(needed: Int64, free: Int64) -> Bool {
        let alert = NSAlert()
        alert.messageText = "The disk may run out of space"
        alert.informativeText = "The frames could take up to \(RenderText.gigabytes(needed)); \(RenderText.gigabytes(free)) is free. Usually they take less."
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Render Anyway")
        return ControlAlert.run(alert) == .alertSecondButtonReturn
    }
}
