import AppKit
import Foundation
import simd

/// Executes `--control` commands directly against `AppState`, driving the same actions as the UI.
extension AppState {
    /// Parses and runs one control-channel command line, always returning a plain-text reply
    /// (`ok ...`, a data line, or `error: ...`).
    ///
    /// Kept `nonisolated` so modal-safe commands (`alert`, `answer`, `notice`, `window-id`,
    /// `quit`, `help`) dispatch via `CFRunLoopPerformBlock` in `.commonModes` and never deadlock
    /// while `NSAlert.runModal()` pauses `DispatchQueue.main` (and `@MainActor`).
    nonisolated func respondToControl(_ line: String) async -> String {
        switch ControlCommand.parse(line) {
        case .failure(let error):
            return "error: \(error)"
        case .success(let command):
            do {
                return try await dispatchControl(command)
            } catch {
                return "error: \(error)"
            }
        }
    }

    /// Routes modal-safe commands through `.commonModes`, refuses non-modal commands cleanly
    /// while an alert or file panel is open, and runs everything else on `@MainActor`.
    private nonisolated func dispatchControl(_ command: ControlCommand) async throws -> String {
        switch command {
        case .help:
            return ControlCommand.helpText

        case .alert:
            return try await ControlAlert.performOnMainRunLoop {
                ControlAlert.describeOpen(in: self)
            }

        case .answer(let button, let text):
            let pressed = try await ControlAlert.performAndWaitForUI {
                try ControlAlert.triggerAnswer(button: button, text: text, in: self)
            }
            let suffix = try await ControlAlert.performOnMainRunLoop {
                ControlAlert.postActionSuffix(in: self)
            }
            return "ok answer \(pressed)\(suffix)"

        case .notice(let clear):
            return try await ControlAlert.performOnMainRunLoop {
                self.noticeReply(clear: clear)
            }

        case .windowID(let target):
            return try await ControlAlert.performOnMainRunLoop {
                try self.windowIDReply(for: target)
            }

        case .quit:
            return try await ControlAlert.performOnMainRunLoop {
                try self.quitReply()
            }

        default:
            break
        }

        // Refuse normal commands immediately while an alert/panel is running modally rather than
        // stalling on `@MainActor` (which waits for `DispatchQueue.main` to resume).
        if let modalTitle = try await ControlAlert.performOnMainRunLoop({ self.tracksModalAlerts ? ControlAlert.openModalTitle : nil }) {
            throw ControlError("an alert is open (\"\(modalTitle)\"): read it with 'alert' or answer it with 'answer'")
        }

        switch command {
        case .menu(let path):
            await FileMenu.finishEditing()
            let canonical = try await ControlAlert.performAndWaitForUI { () throws -> String in
                let (canonicalPath, perform) = try ControlMenuBar.prepareInvocation(path: path)
                // Invoke asynchronously before `performAndWaitForUI`'s marker so a menu item
                // that opens a modal synchronously (e.g. Quit / Close with unsaved changes)
                // never blocks this run-loop callback.
                DispatchQueue.main.async { perform() }
                return canonicalPath
            }
            let suffix = try await ControlAlert.performOnMainRunLoop {
                ControlAlert.postActionSuffix(in: self)
            }
            return "ok menu \(canonical)\(suffix)"

        case .press(let name):
            return try await self.pressControlModalSafe(named: name)

        case .choose(let name, let item):
            return try await self.chooseControlModalSafe(named: name, item: item)

        default:
            return try await self.performControl(command)
        }
    }

    /// `notice`: the notice showing, else the last one shown; `clear` forgets both.
    private func noticeReply(clear: Bool) -> String {
        if clear {
            viewport.clearNoticeHistory()
            return "ok notice clear"
        }
        if let showing = viewport.notice { return "showing: \(showing)" }
        if let last = viewport.lastNotice { return "last: \(last)" }
        return "none"
    }

    private func quitReply() throws -> String {
        guard let requestControlQuit else {
            throw ControlError("quit handler is not wired")
        }
        requestControlQuit()
        return "ok"
    }

    private func windowIDReply(for target: ControlCommand.WindowTarget) throws -> String {
        switch target {
        case .main:
            guard let window = mainWindow else { throw ControlError("main window is not open") }
            return "\(window.windowNumber)"
        case .sheet:
            guard let window = mainWindow else { throw ControlError("main window is not open") }
            guard let sheet = window.attachedSheet else { throw ControlError("no sheet is open") }
            return "\(sheet.windowNumber)"
        case .alert:
            guard tracksModalAlerts, let number = ControlAlert.modalWindowNumber else {
                throw ControlError("no alert is open")
            }
            return "\(number)"
        }
    }

    /// Runs a parsed `ControlCommand` on `AppState`.
    func performControl(_ command: ControlCommand) async throws -> String {
        if command.finishesTextEditing {
            await FileMenu.finishEditing()
        }
        switch command {
        case .help:
            return ControlCommand.helpText

        case .state:
            return controlStateSummary

        case .windowID(let target):
            return try windowIDReply(for: target)

        case .windowSize(let width, let height):
            guard let window = mainWindow else {
                throw ControlError("main window is not open")
            }
            if let width, let height {
                var frame = window.frame
                frame.origin.y += frame.size.height - CGFloat(height)
                frame.size = NSSize(width: width, height: height)
                window.setFrame(frame, display: true)
                workspace.setCompactWindow(window.frame.size.width < WorkspaceMode.compactSidePanelThreshold)
            }
            let size = window.frame.size
            let formatted = "\(Int(size.width.rounded()))x\(Int(size.height.rounded()))"
            return width != nil ? "ok \(formatted)" : formatted

        case .waitSamples(let count, let timeoutSeconds):
            guard let waitForSamples else {
                throw ControlError("viewport is not ready")
            }
            let result = await waitForSamples(count, .milliseconds(Int64(timeoutSeconds * 1000)))
            switch result {
            case .success(let info):
                return "ok samples=\(info.samples)/\(info.target) size=\(info.pixelSize.x)x\(info.pixelSize.y)"
            case .failure(let failure):
                throw ControlError(failure.description)
            }

        case .capture(let path):
            let url = URL(fileURLWithPath: path)
            guard url.pathExtension.lowercased() == "png" else {
                throw ControlError("capture path must end with .png")
            }
            guard let captureViewport else {
                throw ControlError("viewport is not ready")
            }
            do {
                let size = try await captureViewport(url)
                return "ok \(size.x)x\(size.y) \(url.path)"
            } catch {
                throw ControlError("\(error)")
            }

        case .render(let path, let width, let height, let samples, let adaptive):
            let url = URL(fileURLWithPath: path).standardizedFileURL
            let done = try await renderFinalFromControl(
                to: url, width: width, height: height, samples: samples, adaptive: adaptive
            )
            return "ok \(width)x\(height) samples=\(done) \(url.path)"

        case .quit:
            return try quitReply()

        case .presets:
            studio.reloadPresets()
            let names = (studio.builtInPresets + studio.userPresets).map(\.name)
            return names.isEmpty ? "(no presets)" : names.joined(separator: "\n")

        case .preset(let name):
            let preset = try findPreset(named: name)
            load(preset.scene, from: nil, actionName: "Choose Preset")
            return "ok \(preset.name)"

        case .open(let path):
            let url = URL(fileURLWithPath: path)
            do {
                let warning = try await openFileFromControl(url)
                if let warning { return "ok \(url.path) (warning: \(warning))" }
                return "ok \(url.path)"
            } catch let error as ControlError {
                throw error
            } catch {
                throw ControlError("couldn't open \(url.path): \(error.localizedDescription)")
            }

        case .save(let path):
            let url = URL(fileURLWithPath: path)
            guard url.pathExtension.lowercased() == "foldscape" else {
                throw ControlError("save path must end with .foldscape")
            }
            do {
                try writeFile(to: url)
                return "ok \(url.path)"
            } catch {
                throw ControlError("couldn't save \(url.path): \(error.localizedDescription)")
            }

        case .getCamera:
            return formatCamera(shownScene.camera)

        case .setCamera(let yaw, let pitch, let distance, let target):
            if !usesCustomCamera { pause() }
            var next = shownScene.camera
            next.yaw = yaw
            next.pitch = pitch
            next.distance = distance
            if let target { next.target = target }
            let clamped = next.clamped()
            moveCamera { $0 = clamped }
            commitMovingCamera()
            return "ok \(formatCamera(shownScene.camera))"

        case .resetCamera:
            resetCamera()
            return "ok \(formatCamera(shownScene.camera))"

        case .frame:
            return "ok \(formatCamera(try await frameShapeFromControl()))"

        case .getOut:
            return "ok \(formatCamera(try await getOutFromControl()))"

        case .meter:
            let metered = try await meterExposureFromControl()
            return "ok exposure=\(format(metered.exposure, digits: 2)) bright-end=\(format(metered.brightEnd, digits: 4))"

        case .probeCenter:
            guard let measureCenter else {
                throw ControlError("renderer center probe is not ready")
            }
            // The picture on screen, mixed or not, at the detail the viewport draws it with. Before
            // its first frame the viewport's size is still `RenderProgress`'s 1 × 1: a full-HD
            // picture's detail stands in, since a 1-pixel picture's would stop the ray far short
            // of the surface.
            let viewportHeight = viewport.renderProgress.pixelSize.y
            guard let probe = await measureCenter(shownScene, viewportHeight > 1 ? viewportHeight : 1080) else {
                throw ControlError("the GPU couldn't run the center probe")
            }
            switch probe {
            case .surface(let distance):
                // Up to seven significant digits: the GPU measures in single precision, so more would
                // be noise, and fixed decimals read a deep zoom's hit as 0.
                return "ok hit=true distance=\(String(format: "%.7g", distance)) inside=false"
            case .sky:
                return "ok hit=false inside=false"
            case .inside:
                return "ok hit=false inside=true"
            }

        case .eyedropper(let command):
            return try eyedropperReply(command)

        case .lightClick(let tool, let x, let y):
            guard measureSurfaceSpot != nil else { throw ControlError("renderer surface probe is not ready") }
            switch await clickLight(tool, atImageX: x, y: y) {
            case .done(let spot):
                func triple(_ v: SIMD3<Double>) -> String {
                    [v.x, v.y, v.z].map { String(format: "%.7g", $0) }.joined(separator: ",")
                }
                var reply = "ok \(tool.rawValue) point=\(triple(spot.point)) normal=\(triple(spot.normal))"
                if let light = scene.lighting.light(shownLight), light.kind == .local {
                    // The bulb's Distance: from the spot it aims at (step 82-2).
                    reply += " distance=\(String(format: "%.7g", light.localDistance))"
                }
                return reply
            case .noSurface:
                throw ControlError("no surface at that point (sky, the camera inside the shape, or the shader still preparing)")
            case .notForThisLight:
                throw ControlError(tool.needs)
            case .outOfDate:
                throw ControlError("the picture changed while the surface was measured")
            }

        case .patch(let json):
            pause()  // so the patch starts from the frame shown, as `change` does
            let patched: SceneModel
            do {
                patched = try ScenePatch.apply(Data(json.utf8), to: scene)
            } catch let error as ScenePatch.PatchError {
                throw ControlError(error.description)
            }
            guard patched != scene else { return "ok patch (no change)" }
            set(\.self, to: patched, actionName: "Patch Scene")
            return "ok patch"

        case .mutate(let scope, let strength):
            pause()
            let beforeScene = scene
            let previousTask = shapeMutationTask
            mutate(scope, strength: strength, beepOnFailure: false)
            if let task = shapeMutationTask, task != previousTask {
                await task.value
            }
            if scene == beforeScene {
                throw ControlError("\(scope.rawValue) mutation was cancelled or could not find a visible result")
            }
            let effectiveStrength = strength ?? studio.mutationStrength
            return "ok mutate \(scope.rawValue) \(effectiveStrength.rawValue)"

        case .openVariations(let scope):
            openVariations(scope: scope)
            return "ok variations open \(studio.variationsScope.rawValue)"

        case .closeVariations:
            closeVariations()
            return "ok variations close"

        case .pin:
            let snapshot = pinSnapshot()
            return "ok \(snapshot.name) (pins=\(studio.snapshots.count))"

        case .undo:
            guard let undoManager, undoManager.canUndo else {
                throw ControlError("nothing to undo")
            }
            let name = undoManager.undoActionName
            undoManager.undo()
            return name.isEmpty ? "ok" : "ok undo \(name)"

        case .redo:
            guard let undoManager, undoManager.canRedo else {
                throw ControlError("nothing to redo")
            }
            let name = undoManager.redoActionName
            undoManager.redo()
            return name.isEmpty ? "ok" : "ok redo \(name)"

        case .mode(let mode):
            workspace.applyWorkspaceMode(mode)
            return "ok mode \(mode.rawValue)"

        case .appearance(let appearance):
            workspace.windowAppearance = appearance
            return "ok appearance \(appearance.rawValue)"

        case .controls:
            return try await listControls()

        case .press(let name):
            return try await pressControlModalSafe(named: name)

        case .setControl(let name, let value):
            return try await setControl(named: name, to: value)

        case .choose(let name, let item):
            return try await chooseControlModalSafe(named: name, item: item)

        case .menus(let filter):
            return try ControlMenuBar.list(filter: filter)

        case .menu(let path):
            let canonical = try ControlMenuBar.invoke(path: path)
            return "ok menu \(canonical)"

        case .alert:
            return ControlAlert.describeOpen(in: self)

        case .answer(let button, let text):
            let pressed = try ControlAlert.triggerAnswer(button: button, text: text, in: self)
            return "ok answer \(pressed)"

        case .notice(let clear):
            return noticeReply(clear: clear)

        case .tab(let tab):
            workspace.inspectorTab = tab
            workspace.showsInspector = true
            return "ok tab \(tab.rawValue)"

        case .inspector(let on):
            workspace.showsInspector = on
            return "ok inspector \(onOff(on))"

        // What dragging the panel's divider does: a compact window still caps what is shown.
        case .inspectorWidth(let width):
            workspace.inspectorWidth = CGFloat(width)
            workspace.showsInspector = true
            return "ok inspector-width \(width)"

        case .browser(let on, let tab):
            if let tab { workspace.studioBrowserTab = tab }
            workspace.showsStudioBrowser = on
            return "ok browser \(onOff(on)) \(workspace.studioBrowserTab.rawValue)"

        case .pins(let on):
            workspace.showsPinsStrip = on
            return "ok pins \(onOff(on))"

        case .mixer(let on, let amount):
            workspace.showsMixer = on
            if let amount {
                var next = mixer
                next.amount = amount.clamped(to: Mixer.amountRange)
                setMixer(next, actionName: "Change Mix")
            }
            return "ok mixer \(onOff(on)) mix=\(format(mixer.amount, digits: 2))"

        case .mixerTracks(let on, let weights):
            // The weights only where the window's tiles are on: B filled, and on a key or
            // with no keys, not playing. Refused before anything changes.
            if !weights.isEmpty {
                guard mixer.b != nil else { throw ControlError("the mixer's B is empty: fill it first (mixer-b <preset>)") }
                guard mixerApplies else {
                    throw ControlError("the mixer works on a key: not between keys or while playing")
                }
            }
            workspace.showsMixerWeights = on
            if !weights.isEmpty {
                var next = mixer
                for (track, weight) in weights { next.weights[track] = weight.clamped(to: Mixer.Weights.range) }
                setMixer(next, actionName: "Change Mixer Weights")
            }
            return "ok mixer-tracks \(onOff(on)) \(mixerWeightsText)"

        case .timeline(let on):
            workspace.showsTimeline = on
            return "ok timeline \(onOff(on))"

        case .mixerB(let presetName):
            let preset = try findPreset(named: presetName)
            fillMixerB(named: preset.name, from: preset.scene, actionName: "Load into Mixer B")
            return "ok mixer-b \(preset.name)"

        case .shuffleB:
            guard let picked = shuffleMixerB() else {
                throw ControlError("cannot shuffle Mixer B right now")
            }
            return "ok mixer-b \(picked) mix=\(format(mixer.amount, digits: 2))"

        case .addKey:
            guard canAddKey else {
                throw ControlError("cannot add key at \(format(currentTime, digits: 2))s")
            }
            addKey()
            return "ok key at \(format(currentTime, digits: 2))s (keys=\(timeline.moments(in: Track.Name.allCases).count))"

        case .duplicateKey:
            guard canDuplicateKey else {
                throw ControlError("cannot duplicate key at \(format(currentTime, digits: 2))s")
            }
            duplicateSelectedKey()
            return "ok duplicate at \(format(currentTime, digits: 2))s (keys=\(timeline.moments.count))"

        case .closeLoop:
            guard canCloseLoop else {
                throw ControlError("cannot close loop right now")
            }
            closeLoop()
            return "ok close-loop (keys=\(timeline.moments.count))"

        case .stretchKeys:
            guard canStretchKeys else {
                throw ControlError("cannot stretch keys right now")
            }
            stretchKeysToLength()
            return "ok stretch-keys (keys=\(timeline.moments.count))"

        case .quickLoop(let loop):
            guard canApplyQuickLoop(loop) else {
                throw ControlError("cannot apply quick loop '\(loop.title)' right now")
            }
            applyQuickLoop(loop)
            return "ok quick-loop \(loop.rawValue) (keys=\(timeline.moments.count))"

        case .video(let video):
            return try await performVideoControl(video)

        case .timelineInfo, .keys, .keyShow, .keySelect, .keyEdit, .evaluate, .length, .getTime, .play, .pause,
             .loop, .cameraPath, .go, .lane, .zoom, .preview:
            return try await performTimelineControl(command)

        case .time(let seconds):
            pause()
            currentTime = seconds
            return "ok time \(format(currentTime, digits: 2))s"

        case .autoKey(let on):
            autoKey = on
            return "ok auto-key \(onOff(on))"

        case .customCamera(let on):
            setCustomCamera(on)
            return "ok custom-camera \(onOff(on))"

        case .emptyLanes(let on):
            timelineView.showsEmptyLanes = on
            return "ok empty-lanes \(onOff(on))"

        case .lanes(let on):
            timelineView.showsLanes = on
            return "ok lanes \(onOff(on))"

        case .curves(let on, let parameterID):
            if let parameterID {
                guard CurveParameter.parameter(id: parameterID) != nil else {
                    throw ControlError("unknown curve parameter '\(parameterID)'")
                }
                timelineView.selectedCurveParameterID = parameterID
            }
            timelineView.showsCurveEditor = on
            return "ok curves \(onOff(on)) param=\(activeCurveParameter.id)"

        case .smoothTangents:
            guard canSmoothTangents else {
                throw ControlError("cannot smooth tangents for '\(activeCurveParameter.id)' right now")
            }
            smoothTangents()
            return "ok smooth-tangents \(activeCurveParameter.id)"

        case .initKeys:
            guard canInitCurveKeys else {
                throw ControlError("cannot init keys for '\(activeCurveParameter.track.rawValue)' right now")
            }
            initCurveKeys()
            return "ok init-keys \(activeCurveParameter.track.rawValue) (keys=\(timeline.track(activeCurveParameter.track).keys.count))"

        case .move(let mode):
            viewport.moveTarget = mode
            return "ok move \(mode.rawValue)"

        case .quality(let on):
            workspace.showsViewportQuality = on
            return "ok quality \(onOff(on))"

        case .shortcuts(let on):
            workspace.showsShortcuts = on
            return "ok shortcuts \(onOff(on))"

        case .cleanCanvas(let on):
            workspace.setCleanCanvas(on)
            return "ok clean-canvas \(onOff(workspace.isCleanCanvas))"

        case .history(let on):
            workspace.showsUndoHistory = on
            return "ok history \(onOff(on))"

        case .historyJump(let index):
            guard undoHistory.entries.indices.contains(index) else {
                throw ControlError("history index \(index) out of range (0..\(undoHistory.entries.count - 1))")
            }
            jumpToUndoHistory(index: index)
            return "ok history-jump \(undoHistory.currentIndex) \(undoHistory.entries[undoHistory.currentIndex].actionName)"

        case .previewResolution(let preset):
            viewport.previewResolution = preset
            return "ok preview-res \(preset.rawValue)"

        case .fpsFloor(let floor):
            viewport.previewFrameRateFloor = floor
            return "ok fps-floor \(floor.rawValue)"

        case .view(let debugView):
            viewport.debugView = debugView
            return "ok view \(ControlCommand.debugViewName(debugView))"

        case .samples(let count):
            viewport.sampleTarget = count
            return "ok samples \(count)"

        case .denoise(let on):
            viewport.denoise = on
            return "ok denoise \(onOff(on))"

        case .hdr(let on):
            viewport.hdr = on
            return "ok hdr \(onOff(on))"
        }
    }

    // MARK: Helpers

    private func findPreset(named name: String) throws -> Preset {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let match = studio.preset(named: trimmed) { return match }
        studio.reloadPresets()
        if let match = studio.preset(named: trimmed) { return match }
        throw ControlError("unknown preset '\(name)' (run 'presets' to list)")
    }

    private var controlStateSummary: String {
        let cam = shownScene.camera
        let gpuMs = viewport.renderProgress.millisecondsPerSample.map { format($0, digits: 1) } ?? "none"
        let keyCount = timeline.moments(in: Track.Name.allCases).count
        let size = viewport.renderProgress.pixelSize
        let effectiveTarget = viewport.renderProgress.target > 0
            ? viewport.renderProgress.target
            : (viewport.debugView == .shaded ? viewport.sampleTarget : 1)
        let parts = [
            "file=\(quoteIfNeeded(displayName))",
            "unsaved=\(hasUnsavedChanges)",
            "mode=\(workspace.workspaceMode.rawValue)",
            "appearance=\(workspace.windowAppearance.rawValue)",
            "inspector=\(onOff(workspace.showsInspector))",
            "tab=\(workspace.inspectorTab.rawValue)",
            "browser=\(onOff(workspace.showsStudioBrowser))",
            "browser-tab=\(workspace.studioBrowserTab.rawValue)",
            "mixer=\(onOff(workspace.showsMixer))",
            "mix=\(format(mixer.amount, digits: 2))",
            "mixer-b=\(quoteIfNeeded(mixer.b?.name ?? "none"))",
            "mixer-tracks=\(onOff(workspace.showsMixerWeights))",
            "mixer-weights=\(mixerWeightsText.replacingOccurrences(of: " ", with: ","))",
            "timeline=\(onOff(workspace.showsTimeline))",
            "lanes=\(onOff(timelineView.showsLanes))",
            "empty-lanes=\(onOff(timelineView.showsEmptyLanes))",
            "curves=\(onOff(timelineView.showsCurveEditor))",
            "curve-param=\(activeCurveParameter.id)",
            "auto-key=\(onOff(autoKey))",
            "custom-camera=\(onOff(usesCustomCamera))",
            "time=\(format(currentTime, digits: 2))",
            "keys=\(keyCount)",
            "variations=\(onOff(workspace.showsVariations))",
            "variations-scope=\(studio.variationsScope.rawValue)",
            "pins=\(studio.snapshots.count)",
            "pins-strip=\(onOff(workspace.showsPinsStrip))",
            "move=\(viewport.moveTarget.rawValue)",
            "quality=\(onOff(workspace.showsViewportQuality))",
            "shortcuts=\(onOff(workspace.showsShortcuts))",
            "clean-canvas=\(onOff(workspace.isCleanCanvas))",
            "history=\(onOff(workspace.showsUndoHistory))",
            "history-index=\(undoHistory.currentIndex)/\(undoHistory.entries.count - 1)",
            "preview-res=\(viewport.previewResolution.rawValue)",
            "fps-floor=\(viewport.previewFrameRateFloor.rawValue)",
            "view=\(ControlCommand.debugViewName(viewport.debugView))",
            "samples=\(viewport.renderProgress.samples)/\(effectiveTarget)",
            "sample-target=\(viewport.sampleTarget)",
            "preview=\(viewport.renderProgress.isPreview)",
            "gpu-ms=\(gpuMs)",
            "size=\(size.x)x\(size.y)",
            "aspect=\(viewport.aspectLock.shortName)",
            "guides=\(viewport.compositionGuides.shortName(ratio: viewport.aspectLock.ratio))",
            "light-guide=\(lightGuideText)",
            "denoise=\(onOff(viewport.denoise))",
            "hdr=\(onOff(viewport.hdr))",
            formatCamera(cam),
        ]
        return parts.joined(separator: " ")
    }

    /// The camera as text that reads back: every number in Swift's shortest form that gives the
    /// same `Double` again (`0.000145`, `2.7e-05`, `45.0`), which `camera` takes as written
    /// (all but the field of view, which it has no argument for). Fixed decimals lost a deep
    /// zoom, whose distance is a few hundred-thousandths: it read `dist=0.000`, which `camera`
    /// refuses.
    private func formatCamera(_ camera: OrbitCamera) -> String {
        "yaw=\(camera.yaw) pitch=\(camera.pitch) dist=\(camera.distance) "
            + "target=\(camera.target.x),\(camera.target.y),\(camera.target.z) "
            + "fov=\(camera.fieldOfView)"
    }

    private func onOff(_ on: Bool) -> String { on ? "on" : "off" }

    /// The Light Guide drawn over the picture now (step 83): `none`, or where its parts are,
    /// 0…1 across and down the picture: `bulb:0.412,0.305/aim:0.5,0.5`, a part that isn't
    /// drawn left out (a bulb behind the camera), `/ring` after them when a beam's rim is.
    private var lightGuideText: String {
        guard let guide = lightGuideNow, !guide.isEmpty else { return "none" }
        func place(_ name: String, _ at: SIMD2<Double>?) -> String? {
            at.map { "\(name):\(String(format: "%.4g", $0.x)),\(String(format: "%.4g", $0.y))" }
        }
        let parts = [place("bulb", guide.bulb), place("aim", guide.aim), guide.beamRing.isEmpty ? nil : "ring"]
        let text = parts.compactMap { $0 }.joined(separator: "/")
        return text.isEmpty ? "line" : text
    }

    /// The mixer's four weights, in the Tracks line's order: "shape=1.00 surface=0.50 …".
    private var mixerWeightsText: String {
        Mixer.Channel.tracks.map { "\($0.rawValue)=\(format(mixer.weights[$0], digits: 2))" }.joined(separator: " ")
    }

    /// `eyedropper …` (step 70b-2): the gradient ramp's readouts and its click, as the mouse gets
    /// them; `eyedropper mask …` (step 70e-2): the same for the Material Mask's band bar.
    private func eyedropperReply(_ command: ControlCommand.EyedropperCommand) throws -> String {
        switch command {
        case .at(let x, let y):
            guard let value = readDriverValue?(x, y) else { return "ok none" }
            let place = GradientRamp.barPosition(ofDriver: value, material: scene.material.clamped())
            let side = place.side < 0 ? " below-min" : (place.side > 0 ? " above-max" : "")
            return "ok value=\(format(value, digits: 4)) position=\(format(place.u, digits: 4))\(side)"

        case .pick(let x, let y, let forcingNew):
            switch pickGradientStop(atImageX: x, y: y, forcingNew: forcingNew) {
            case .nothing: return "ok none"
            case .found(let stop): return "ok found \(stop + 1)"
            case .added(let stop):
                let position = scene.material.clamped().gradientPositions[stop]
                return "ok added \(stop + 1) position=\(format(position, digits: 4))"
            case .full: throw ControlError("the gradient already has \(Material.gradientCountRange.upperBound) colors")
            }

        case .highlight(let stop):
            if let stop, stop >= scene.material.clamped().gradientCount {
                throw ControlError("the gradient has \(scene.material.clamped().gradientCount) colors")
            }
            viewport.highlightedStop = stop
            return stop.map { "ok highlight \($0 + 1)" } ?? "ok highlight off"

        case .histogram:
            // Asked for here if no view shows it (the Color tab is closed).
            let readout = viewport.driverReadout
            if !readout.isWanted {
                readout.isWanted = true
                readout.isWanted = false
            }
            guard let histogram = readout.histogram, histogram.total > 0 else { return "ok none" }
            let heights = histogram.heights
            let peak = heights.bins.indices.max { heights.bins[$0] < heights.bins[$1] } ?? 0
            let filled = heights.bins.filter { $0 > 0 }.count
            let share = { (count: Float) in self.format(Double(count / histogram.total), digits: 3) }
            return "ok bins=\(heights.bins.count) filled=\(filled) peak=\(format((Double(peak) + 0.5) / Double(heights.bins.count), digits: 3))"
                + " below-min=\(share(histogram.below)) above-max=\(share(histogram.above))"
                + " heights=" + heights.bins.map { String(Int(($0 * 9).rounded())) }.joined()

        case .maskAt(let x, let y):
            let mask = scene.material.mask.clamped()
            guard mask.isEnabled else { throw ControlError("the Material Mask is off") }
            guard let value = readMaskValue?(x, y) else { return "ok none" }
            return "ok value=\(format(value, digits: 4)) weight=\(format(mask.weight(at: value), digits: 4))"

        case .maskPick(let x, let y):
            guard scene.material.mask.isEnabled else { throw ControlError("the Material Mask is off") }
            guard centerMaskBand(atImageX: x, y: y) else { return "ok none" }
            return "ok position=\(format(scene.material.mask.position, digits: 4))"

        case .maskHistogram:
            guard scene.material.mask.isEnabled else { throw ControlError("the Material Mask is off") }
            // Asked for here if no view shows it (the Surface tab is closed).
            let readout = viewport.driverReadout
            if !readout.maskIsWanted {
                readout.maskIsWanted = true
                readout.maskIsWanted = false
            }
            guard let histogram = readout.maskHistogram, histogram.total > 0 else { return "ok none" }
            let heights = histogram.heights
            let peak = heights.indices.max { heights[$0] < heights[$1] } ?? 0
            let step = (histogram.span.upperBound - histogram.span.lowerBound) / Double(heights.count)
            let share = { (count: Float) in self.format(Double(count / histogram.total), digits: 3) }
            return "ok span=\(format(histogram.span.lowerBound, digits: 3))..\(format(histogram.span.upperBound, digits: 3))"
                + " bins=\(heights.count) filled=\(heights.filter { $0 > 0 }.count)"
                + " peak=\(format(histogram.span.lowerBound + (Double(peak) + 0.5) * step, digits: 3))"
                + " below=\(share(histogram.below)) above=\(share(histogram.above))"
                + " heights=" + heights.map { String(Int(($0 * 9).rounded())) }.joined()
        }
    }

    private func format(_ value: Double, digits: Int) -> String {
        String(format: "%.\(digits)f", value)
    }

    private func quoteIfNeeded(_ value: String) -> String {
        value.contains(where: \.isWhitespace) ? "\"\(value)\"" : value
    }
}
