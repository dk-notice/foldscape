import AppKit
import Foundation
import simd

/// Executes `--control` commands directly against `AppState`, driving the same actions as the UI.
extension AppState {
    /// Parses and runs one control-channel command line, always returning a plain-text reply
    /// (`ok ...`, a data line, or `error: ...`).
    func respondToControl(_ line: String) async -> String {
        switch ControlCommand.parse(line) {
        case .failure(let error):
            return "error: \(error)"
        case .success(let command):
            do {
                return try await performControl(command)
            } catch {
                return "error: \(error)"
            }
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
            guard let window = mainWindow else {
                throw ControlError("main window is not open")
            }
            switch target {
            case .main:
                return "\(window.windowNumber)"
            case .sheet:
                guard let sheet = window.attachedSheet else {
                    throw ControlError("no sheet is open")
                }
                return "\(sheet.windowNumber)"
            }

        case .windowSize(let width, let height):
            guard let window = mainWindow else {
                throw ControlError("main window is not open")
            }
            if let width, let height {
                var frame = window.frame
                frame.origin.y += frame.size.height - CGFloat(height)
                frame.size = NSSize(width: width, height: height)
                window.setFrame(frame, display: true)
                setCompactWindow(window.frame.size.width < WorkspaceMode.compactSidePanelThreshold)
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

        case .quit:
            guard let requestControlQuit else {
                throw ControlError("quit handler is not wired")
            }
            requestControlQuit()
            return "ok"

        case .presets:
            reloadPresets()
            let names = (builtInPresets + userPresets).map(\.name)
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
            switch await frameShapeFromControl() {
            case .success(let camera):
                return "ok \(formatCamera(camera))"
            case .failure(let error):
                throw error
            }

        case .getOut:
            switch await getOutFromControl() {
            case .success(let camera):
                return "ok \(formatCamera(camera))"
            case .failure(let error):
                throw error
            }

        case .probeCenter:
            guard let measureCenter else {
                throw ControlError("renderer center probe is not ready")
            }
            // The picture on screen, mixed or not, at the detail the viewport draws it with. Before
            // its first frame the viewport's size is still `RenderProgress`'s 1 × 1: a full-HD
            // picture's detail stands in, since a 1-pixel picture's would stop the ray far short
            // of the surface.
            let viewportHeight = renderProgress.pixelSize.y
            guard let probe = await measureCenter(shownScene, viewportHeight > 1 ? viewportHeight : 1080) else {
                throw ControlError("the GPU couldn't run the center probe")
            }
            switch probe {
            case .surface(let distance):
                return "ok hit=true distance=\(format(distance, digits: 4)) inside=false"
            case .sky:
                return "ok hit=false inside=false"
            case .inside:
                return "ok hit=false inside=true"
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
            let effectiveStrength = strength ?? mutationStrength
            return "ok mutate \(scope.rawValue) \(effectiveStrength.rawValue)"

        case .openVariations(let scope):
            openVariations(scope: scope)
            return "ok variations open \(variationsScope.rawValue)"

        case .closeVariations:
            closeVariations()
            return "ok variations close"

        case .pin:
            let snapshot = pinSnapshot()
            return "ok \(snapshot.name) (pins=\(snapshots.count))"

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
            applyWorkspaceMode(mode)
            return "ok mode \(mode.rawValue)"

        case .appearance(let appearance):
            windowAppearance = appearance
            return "ok appearance \(appearance.rawValue)"

        case .controls:
            return try await listControls()

        case .press(let name):
            return try await pressControl(named: name)

        case .setControl(let name, let value):
            return try await setControl(named: name, to: value)

        case .choose(let name, let item):
            return try await chooseControl(named: name, item: item)

        case .tab(let tab):
            inspectorTab = tab.inspectorTab
            showsInspector = true
            return "ok tab \(tab.rawValue)"

        case .inspector(let on):
            showsInspector = on
            return "ok inspector \(on ? "on" : "off")"

        case .browser(let on, let tab):
            if let tab { studioBrowserTab = tab.studioBrowserTab }
            showsStudioBrowser = on
            return "ok browser \(on ? "on" : "off") \(studioBrowserTab.rawValue)"

        case .pins(let on):
            showsPinsStrip = on
            return "ok pins \(on ? "on" : "off")"

        case .mixer(let on, let amount):
            showsMixer = on
            if let amount {
                var next = mixer
                next.amount = amount.clamped(to: Mixer.amountRange)
                setMixer(next, actionName: "Change Mix")
            }
            return "ok mixer \(on ? "on" : "off") mix=\(format(mixer.amount, digits: 2))"

        case .timeline(let on):
            showsTimeline = on
            return "ok timeline \(on ? "on" : "off")"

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

        case .time(let seconds):
            pause()
            currentTime = seconds
            return "ok time \(format(currentTime, digits: 2))s"

        case .autoKey(let on):
            autoKey = on
            return "ok auto-key \(on ? "on" : "off")"

        case .customCamera(let on):
            setCustomCamera(on)
            return "ok custom-camera \(on ? "on" : "off")"

        case .emptyLanes(let on):
            showsEmptyLanes = on
            return "ok empty-lanes \(on ? "on" : "off")"

        case .lanes(let on):
            showsLanes = on
            return "ok lanes \(on ? "on" : "off")"

        case .curves(let on, let parameterID):
            if let parameterID {
                guard CurveParameter.parameter(id: parameterID) != nil else {
                    throw ControlError("unknown curve parameter '\(parameterID)'")
                }
                selectedCurveParameterID = parameterID
            }
            showsCurveEditor = on
            return "ok curves \(on ? "on" : "off") param=\(activeCurveParameter.id)"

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
            moveTarget = mode.moveTarget
            return "ok move \(mode.rawValue)"

        case .quality(let on):
            showsViewportQuality = on
            return "ok quality \(on ? "on" : "off")"

        case .shortcuts(let on):
            showsShortcuts = on
            return "ok shortcuts \(on ? "on" : "off")"

        case .cleanCanvas(let on):
            setCleanCanvas(on)
            return "ok clean-canvas \(isCleanCanvas ? "on" : "off")"

        case .history(let on):
            showsUndoHistory = on
            return "ok history \(on ? "on" : "off")"

        case .historyJump(let index):
            guard undoHistory.entries.indices.contains(index) else {
                throw ControlError("history index \(index) out of range (0..\(undoHistory.entries.count - 1))")
            }
            jumpToUndoHistory(index: index)
            return "ok history-jump \(undoHistory.currentIndex) \(undoHistory.entries[undoHistory.currentIndex].actionName)"

        case .previewResolution(let preset):
            previewResolution = preset
            return "ok preview-res \(preset.rawValue)"

        case .fpsFloor(let floor):
            previewFrameRateFloor = floor
            return "ok fps-floor \(floor.rawValue)"

        case .view(let debugView):
            self.debugView = debugView
            return "ok view \(ControlCommand.debugViewName(debugView))"

        case .samples(let count):
            sampleTarget = count
            return "ok samples \(count)"

        case .denoise(let on):
            denoise = on
            return "ok denoise \(on ? "on" : "off")"

        case .hdr(let on):
            hdr = on
            return "ok hdr \(on ? "on" : "off")"
        }
    }

    // MARK: Helpers

    private func findPreset(named name: String) throws -> Preset {
        let needle = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = builtInPresets + userPresets
        if let match = all.first(where: { $0.name.lowercased() == needle }) {
            return match
        }
        reloadPresets()
        if let match = (builtInPresets + userPresets).first(where: { $0.name.lowercased() == needle }) {
            return match
        }
        throw ControlError("unknown preset '\(name)' (run 'presets' to list)")
    }

    private var controlStateSummary: String {
        let cam = shownScene.camera
        let gpuMs = renderProgress.millisecondsPerSample.map { format($0, digits: 1) } ?? "none"
        let keyCount = timeline.moments(in: Track.Name.allCases).count
        let size = renderProgress.pixelSize
        let effectiveTarget = renderProgress.target > 0
            ? renderProgress.target
            : (debugView == .shaded ? sampleTarget : 1)
        let parts = [
            "file=\(quoteIfNeeded(displayName))",
            "unsaved=\(hasUnsavedChanges)",
            "mode=\(workspaceMode.rawValue)",
            "appearance=\(windowAppearance.rawValue)",
            "inspector=\(showsInspector ? "on" : "off")",
            "tab=\(inspectorTab.rawValue)",
            "browser=\(showsStudioBrowser ? "on" : "off")",
            "browser-tab=\(studioBrowserTab.rawValue)",
            "mixer=\(showsMixer ? "on" : "off")",
            "mix=\(format(mixer.amount, digits: 2))",
            "mixer-b=\(quoteIfNeeded(mixer.b?.name ?? "none"))",
            "timeline=\(showsTimeline ? "on" : "off")",
            "lanes=\(showsLanes ? "on" : "off")",
            "empty-lanes=\(showsEmptyLanes ? "on" : "off")",
            "curves=\(showsCurveEditor ? "on" : "off")",
            "curve-param=\(activeCurveParameter.id)",
            "auto-key=\(autoKey ? "on" : "off")",
            "custom-camera=\(usesCustomCamera ? "on" : "off")",
            "time=\(format(currentTime, digits: 2))",
            "keys=\(keyCount)",
            "variations=\(showsVariations ? "on" : "off")",
            "variations-scope=\(variationsScope.rawValue)",
            "pins=\(snapshots.count)",
            "pins-strip=\(showsPinsStrip ? "on" : "off")",
            "move=\(moveTarget.rawValue)",
            "quality=\(showsViewportQuality ? "on" : "off")",
            "shortcuts=\(showsShortcuts ? "on" : "off")",
            "clean-canvas=\(isCleanCanvas ? "on" : "off")",
            "history=\(showsUndoHistory ? "on" : "off")",
            "history-index=\(undoHistory.currentIndex)/\(undoHistory.entries.count - 1)",
            "preview-res=\(previewResolution.rawValue)",
            "fps-floor=\(previewFrameRateFloor.rawValue)",
            "view=\(ControlCommand.debugViewName(debugView))",
            "samples=\(renderProgress.samples)/\(effectiveTarget)",
            "sample-target=\(sampleTarget)",
            "preview=\(renderProgress.isPreview)",
            "gpu-ms=\(gpuMs)",
            "size=\(size.x)x\(size.y)",
            "denoise=\(denoise ? "on" : "off")",
            "hdr=\(hdr ? "on" : "off")",
            formatCamera(cam),
        ]
        return parts.joined(separator: " ")
    }

    private func formatCamera(_ camera: OrbitCamera) -> String {
        "yaw=\(format(camera.yaw, digits: 2)) pitch=\(format(camera.pitch, digits: 2)) "
            + "dist=\(format(camera.distance, digits: 3)) "
            + "target=\(format(camera.target.x, digits: 3)),\(format(camera.target.y, digits: 3)),\(format(camera.target.z, digits: 3)) "
            + "fov=\(format(camera.fieldOfView, digits: 1))"
    }

    private func format(_ value: Double, digits: Int) -> String {
        String(format: "%.\(digits)f", value)
    }

    private func quoteIfNeeded(_ value: String) -> String {
        value.contains(where: \.isWhitespace) ? "\"\(value)\"" : value
    }
}

private extension ControlCommand.Tab {
    var inspectorTab: InspectorTab {
        switch self {
        case .shape: .shape
        case .surface: .surface
        case .light: .light
        case .camera: .camera
        }
    }
}

private extension ControlCommand.BrowserTab {
    var studioBrowserTab: StudioBrowserTab {
        switch self {
        case .presets: .presets
        case .forms: .forms
        case .vary: .vary
        }
    }
}

private extension ControlCommand.MoveMode {
    var moveTarget: MoveTarget {
        switch self {
        case .camera: .camera
        case .light: .light
        case .fractal: .fractal
        }
    }
}
