import Foundation

/// Visual hunting studio actions on `AppState`: Scoped Mutate, 3×3 Variations grid, Pin Snapshot
/// strip (`⌘B`), and Mixer Shuffle B.
extension AppState {
    // MARK: Scoped Mutate & Variations

    /// Cancels any in-flight camera-safe `Mutate Shape` probe so an older result can never land
    /// after another edit, drag, undo, scrub, or scene load.
    func cancelShapeMutation() {
        shapeMutationTask?.cancel()
    }

    /// Camera currently driving the viewport: `customCamera` (or its in-flight drag) when Custom
    /// Camera preview is active, otherwise `scene.camera`.
    var activeViewportCamera: OrbitCamera {
        usesCustomCamera ? (movingCamera ?? customCamera ?? scene.camera) : scene.camera
    }

    /// Active mixer blend affecting the viewport, or nil when Mixer is off / between timeline keys.
    var activeViewportMixer: Mixer? {
        mixerApplies && mixer.isMixing ? mixer : nil
    }

    /// Mutates one scope (Shape, Surface, or Light) at the chosen strength as one undo step.
    /// When the renderer's GPU probe is wired, re-rolls candidates that engulf the camera (red),
    /// vanish at Retina detail, or extinguish the rendered frame to near-black—probing the mixed
    /// `shownScene` at the viewport's aspect ratio while still editing End A (falling back to
    /// `getOut` / `frameShape` on Shape only as a last resort).
    func mutate(_ scope: Mutation.Scope, strength: Mutation.Strength? = nil, seed: UInt64? = nil,
                beepOnFailure: Bool = true) {
        // Pause first so `scene` reads the frame currently shown on screen rather than the old cursor.
        pause()
        let strength = strength ?? mutationStrength
        let nextSeed = seed ?? nextStudioSeed()
        let activeCamera = activeViewportCamera
        let activeMixer = activeViewportMixer
        var base = scene
        base.camera = activeCamera
        if let resolveMutation {
            cancelShapeMutation()
            let baseTime = currentTime
            let baseFile = fileURL
            let baseUsesCustomCamera = usesCustomCamera
            let aspect = viewportAspect
            let display: (@Sendable (SceneModel) -> SceneModel)? = activeMixer.map { active in
                { @Sendable candidate in active.applied(to: candidate) }
            }
            shapeMutationTask = Task {
                let safe = await resolveMutation(scope, base, strength, nextSeed, aspect, display)
                guard !Task.isCancelled else { return }
                guard !isPlaying, !isEditingDrag, fileURL == baseFile,
                      Timeline.isSameMoment(currentTime, baseTime),
                      usesCustomCamera == baseUsesCustomCamera,
                      activeViewportMixer == activeMixer else { return }
                switch scope {
                case .shape:
                    guard scene.fractal == base.fractal, scene.placement == base.placement,
                          activeViewportCamera == base.camera, scene.lens == base.lens else { return }
                case .surface:
                    guard scene.material == base.material, scene.fractal == base.fractal else { return }
                case .light:
                    guard scene.lighting == base.lighting, scene.fractal == base.fractal else { return }
                }
                guard let safe else {
                    if beepOnFailure { onBeep() }
                    return
                }
                applyMutatedScene(safe, scope: scope, actionName: scope.actionName, baseCamera: base.camera)
            }
            return
        }
        cancelShapeMutation()
        let mutated = Mutation.apply(scope, strength: strength, to: base, seed: nextSeed)
        applyMutatedScene(mutated, scope: scope, actionName: scope.actionName, baseCamera: base.camera)
    }

    /// Applies a Platonic symmetry to the current fractal as one undo step, pausing playback first.
    func applySymmetry(_ symmetry: Symmetry, centreAt place: Symmetry.CentrePlace) {
        pause()
        cancelShapeMutation()
        set(\.fractal, to: scene.fractal.withSymmetry(symmetry, centreAt: place),
            actionName: "Set \(symmetry.name) Symmetry")
    }

    /// Applies a scene picked from the 3×3 Variations grid as one undo step, preserving the camera
    /// unless a last-resort `getOut` or `frameShape` fallback had to move it.
    func applyVariation(_ variant: SceneModel, scope: Mutation.Scope, baseCamera: OrbitCamera? = nil) {
        cancelShapeMutation()
        applyMutatedScene(variant, scope: scope, actionName: "Pick \(scope.name) Variation",
                          baseCamera: baseCamera)
    }

    private func applyMutatedScene(_ mutated: SceneModel, scope: Mutation.Scope, actionName: String,
                                   baseCamera: OrbitCamera? = nil) {
        pause()
        let priorCamera = baseCamera ?? activeViewportCamera
        var edited = scene
        var movedCustomCamera: OrbitCamera?
        switch scope {
        case .shape:
            edited.fractal = mutated.fractal
            if mutated.camera != priorCamera {
                if usesCustomCamera {
                    movedCustomCamera = mutated.camera
                } else {
                    edited.camera = mutated.camera
                }
            }
        case .surface:
            edited.material = mutated.material
        case .light:
            edited.lighting = mutated.lighting
        }
        guard edited != scene || movedCustomCamera != nil else { return }
        if let movedCustomCamera {
            movingCamera = nil
            storeCustomCamera(movedCustomCamera)
        }
        guard edited != scene else { return }
        let movesCamera = edited.camera != scene.camera
        let next = document.editing(edited, at: currentTime, autoKey: autoKey)
        syncUnkeyedPreview(for: edited)
        let documentChanged = next.keepingCameras(of: document) != document
        if movesCamera { movingCamera = nil }
        guard documentChanged else {
            // Transient unkeyed preview only: step an unkeyed live camera out of an engulfing
            // fractal without polluting Undo History or altering any committed Camera key.
            if movesCamera, document.timeline.track(.camera).keys.isEmpty {
                self.scene.camera = edited.camera
            }
            return
        }
        let existingCameraKeyID: UUID? = {
            guard movesCamera else { return nil }
            let oldKeys = document.timeline.track(.camera).keys
            let newKeys = next.timeline.track(.camera).keys
            guard newKeys.count == oldKeys.count else { return nil }
            return oldKeys.first { old in
                newKeys.contains { $0.id == old.id && $0.scene.camera != old.scene.camera }
            }?.id
        }()
        let needsCameraUndo = movesCamera
            && (document.timeline.track(.camera).keys.isEmpty || existingCameraKeyID != nil)
        inUndoGroup {
            applyDocument(next, actionName: actionName)
            if needsCameraUndo {
                setMutatedCamera(edited.camera, cameraKeyID: existingCameraKeyID, actionName: actionName)
            }
        }
    }

    /// Opens the docked 3×3 Variations grid inside the Studio Drawer (`Vary` tab), scoped to
    /// `scope` (or the current inspector tab's scope). Pauses playback first so thumbnails render
    /// immediately from the paused frame instead of yielding.
    func openVariations(scope: Mutation.Scope? = nil) {
        pause()
        if let scope {
            variationsScope = scope
        } else {
            switch inspectorTab {
            case .shape: variationsScope = .shape
            case .surface: variationsScope = .surface
            case .light: variationsScope = .light
            case .camera: break
            }
        }
        let prior: (wasOpen: Bool, tab: StudioBrowserTab, inspectorWasOpen: Bool)? = showsVariations
            ? nil
            : (showsStudioBrowser, studioBrowserTab == .vary ? .presets : studioBrowserTab, showsInspector)
        rerollVariations()
        studioBrowserTab = .vary
        showsStudioBrowser = true
        if let prior {
            preVariationsDrawerState = (wasOpen: prior.wasOpen, tab: prior.tab,
                                        hidInspector: prior.inspectorWasOpen && !showsInspector)
        }
    }

    /// Leaves the docked `Vary` tab, restoring the Studio Drawer's prior open state and tab (and
    /// reopening the Inspector if opening Variations hid it in a compact window), or switching
    /// back to `Presets` otherwise.
    func closeVariations() {
        guard showsVariations else { return }
        if let previous = preVariationsDrawerState {
            preVariationsDrawerState = nil
            studioBrowserTab = previous.tab
            showsStudioBrowser = previous.wasOpen
            if previous.hidInspector && (!previous.wasOpen || !isCompactWindow) {
                showsInspector = true
            }
        } else {
            studioBrowserTab = .presets
        }
    }

    func rerollVariations() {
        variationsSeed = nextStudioSeed()
    }

    func nextStudioSeed() -> UInt64 {
        studioSeedCounter &+= 1
        return studioSeedCounter &* 0x9E37_79B9_7F4A_7C15 ^ 0xD1B5_4A32_D192_ED03
    }

    // MARK: Pin Snapshots (⌘B)

    /// Captures the current on-screen scene (mix included) as an ephemeral visual breadcrumb and
    /// opens the bottom Pins strip so the new thumbnail appears immediately.
    @discardableResult
    func pinSnapshot(_ customScene: SceneModel? = nil, name: String? = nil) -> Snapshot {
        let label = name ?? "Pin \(nextSnapshotNumber)"
        nextSnapshotNumber += 1
        let snapshot = Snapshot(name: label, scene: (customScene ?? shownScene).clamped())
        snapshots.append(snapshot)
        showsPinsStrip = true
        return snapshot
    }

    func removeSnapshot(id: Snapshot.ID) {
        snapshots.removeAll { $0.id == id }
        if snapshots.isEmpty { showsPinsStrip = false }
    }

    func clearSnapshots() {
        snapshots.removeAll()
        showsPinsStrip = false
    }

    /// Jumps back to a pinned snapshot (scene + camera) as one undo step, keeping `fileURL` intact
    /// and returning the mixer slider to A so the exact snapshot shows.
    func loadSnapshot(_ snapshot: Snapshot) {
        pause()
        cancelGroundProbe()
        cancelShapeMutation()
        stillWheelCommit?.cancel()
        stillWheelCommit = nil
        movingCamera = nil
        movingLighting = nil
        movingPlacement = nil
        setCustomCamera(false)
        clearUnkeyedPreview()
        let clamped = snapshot.scene.clamped()
        var next = document.editing(clamped, at: currentTime, autoKey: true)
        next.mixer.amount = 0
        inUndoGroup {
            applyDocument(next, actionName: "Load Snapshot")
            self.scene.camera = clamped.camera
        }
    }

    /// Sends two pinned snapshots straight to Mixer A and B at 50 % as one undo step.
    func sendSnapshotsToMixer(a: Snapshot, b: Snapshot) {
        pause()
        cancelGroundProbe()
        cancelShapeMutation()
        stillWheelCommit?.cancel()
        stillWheelCommit = nil
        movingCamera = nil
        movingLighting = nil
        movingPlacement = nil
        setCustomCamera(false)
        clearUnkeyedPreview()
        let sceneA = a.scene.clamped()
        let sceneB = b.scene.clamped()
        var next = document.editing(sceneA, at: currentTime, autoKey: true)
        next.mixer.b = Mixer.Channel(name: b.name, from: sceneB)
        next.mixer.amount = 0.5
        showsMixer = true
        inUndoGroup {
            applyDocument(next, actionName: "Mix Snapshots")
            self.scene.camera = sceneA.camera
        }
    }

    /// Appends a pinned snapshot as a Timeline key (at 0 s if empty, otherwise 2 s after the last
    /// key) as one undo step, expanding timeline length when needed.
    func addSnapshotToTimeline(_ snapshot: Snapshot) {
        pause()
        var next = document
        let targetTime: Double
        if next.timeline.isEmpty {
            targetTime = 0
        } else {
            let lastTime = next.timeline.moments(in: Track.Name.allCases).last?.time ?? 0
            targetTime = lastTime + 2
            if targetTime > next.timeline.length {
                next.timeline.length = targetTime
            }
        }
        let landed = next.addKey(snapshot.scene.clamped(), at: targetTime, in: Track.Name.allCases)
        showsTimeline = true
        applyDocument(next, actionName: "Add Snapshot to Timeline")
        currentTime = landed
    }

    /// Appends every pinned snapshot sequentially to the Timeline (2 s apart, starting at 0 s if
    /// empty or 2 s after the last existing key) as one undo step.
    func addAllSnapshotsToTimeline() {
        guard !snapshots.isEmpty else { return }
        pause()
        var next = document
        var nextTime: Double
        if next.timeline.isEmpty {
            nextTime = 0
        } else {
            let lastTime = next.timeline.moments(in: Track.Name.allCases).last?.time ?? 0
            nextTime = lastTime + 2
        }
        var landed = currentTime
        for snapshot in snapshots {
            if nextTime > next.timeline.length {
                next.timeline.length = nextTime
            }
            landed = next.addKey(snapshot.scene.clamped(), at: nextTime, in: Track.Name.allCases)
            nextTime = landed + 2
        }
        showsTimeline = true
        let actionName = snapshots.count == 1 ? "Add Snapshot to Timeline" : "Add Snapshots to Timeline"
        applyDocument(next, actionName: actionName)
        currentTime = landed
    }

    // MARK: Mixer Shuffle B

    /// True when at least one preset or pinned snapshot is available to shuffle into Mixer B.
    var canShuffleMixerB: Bool {
        !shuffleCandidates.isEmpty && mixerApplies
    }

    private var shuffleCandidates: [(name: String, scene: SceneModel)] {
        builtInPresets.map { ($0.name, $0.scene) }
            + userPresets.map { ($0.name, $0.scene) }
            + snapshots.map { ($0.name, $0.scene) }
    }

    /// Loads a different preset or pinned snapshot into Mixer B as one undo step.
    /// When the Mix slider is at 0 %, nudges it to 50 % so a blend appears immediately (both B and
    /// Mix revert together on Undo).
    @discardableResult
    func shuffleMixerB(seed: UInt64? = nil) -> String? {
        guard mixerApplies else { return nil }
        let all = shuffleCandidates
        guard !all.isEmpty else { return nil }
        let currentBName = mixer.b?.name
        let filtered = all.filter { $0.name != currentBName }
        let pool = filtered.isEmpty ? all : filtered
        let raw = seed ?? nextStudioSeed()
        let index = Int(raw % UInt64(pool.count))
        let pick = pool[index]
        var nextMixer = mixer
        nextMixer.b = Mixer.Channel(name: pick.name, from: pick.scene)
        if nextMixer.amount == 0 {
            nextMixer.amount = 0.5
        }
        showsMixer = true
        setMixer(nextMixer, actionName: "Shuffle B")
        return pick.name
    }
}
