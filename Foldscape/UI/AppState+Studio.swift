import Foundation

/// Visual hunting studio actions on `AppState`: Scoped Mutate, 3×3 Variations grid, Pin Snapshot
/// strip (`⌘B`), and Mixer Shuffle B.
extension AppState {
    // MARK: Scoped Mutate & Variations

    /// Mutates one scope (Shape, Surface, or Light) at the chosen strength as one undo step.
    func mutate(_ scope: Mutation.Scope, strength: Mutation.Strength? = nil, seed: UInt64? = nil) {
        // Pause first so `scene` reads the frame currently shown on screen rather than the old cursor.
        pause()
        let strength = strength ?? mutationStrength
        let nextSeed = seed ?? nextStudioSeed()
        let mutated = Mutation.apply(scope, strength: strength, to: scene, seed: nextSeed)
        applyMutatedScene(mutated, scope: scope, actionName: scope.actionName)
    }

    /// Applies a Platonic symmetry to the current fractal as one undo step, pausing playback first.
    func applySymmetry(_ symmetry: Symmetry, centreAt place: Symmetry.CentrePlace) {
        pause()
        set(\.fractal, to: scene.fractal.withSymmetry(symmetry, centreAt: place),
            actionName: "Set \(symmetry.name) Symmetry")
    }

    /// Applies a scene picked from the 3×3 Variations grid as one undo step, preserving the camera.
    func applyVariation(_ variant: SceneModel, scope: Mutation.Scope) {
        applyMutatedScene(variant, scope: scope, actionName: "Pick \(scope.name) Variation")
    }

    private func applyMutatedScene(_ mutated: SceneModel, scope: Mutation.Scope, actionName: String) {
        switch scope {
        case .shape:
            set(\.fractal, to: mutated.fractal, actionName: actionName)
        case .surface:
            set(\.material, to: mutated.material, actionName: actionName)
        case .light:
            set(\.lighting, to: mutated.lighting, actionName: actionName)
        }
    }

    /// Opens the 3×3 Variations grid scoped to `scope` (or the current tab's scope).
    /// Pauses playback first so thumbnails render immediately from the paused frame instead of yielding.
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
        rerollVariations()
        showsVariations = true
    }

    func rerollVariations() {
        variationsSeed = nextStudioSeed()
    }

    func nextStudioSeed() -> UInt64 {
        studioSeedCounter &+= 1
        return studioSeedCounter &* 0x9E37_79B9_7F4A_7C15 ^ 0xD1B5_4A32_D192_ED03
    }

    // MARK: Pin Snapshots (⌘B)

    /// Captures the current on-screen scene (mix included) as an ephemeral visual breadcrumb.
    @discardableResult
    func pinSnapshot(_ customScene: SceneModel? = nil, name: String? = nil) -> Snapshot {
        let label = name ?? "Pin \(nextSnapshotNumber)"
        nextSnapshotNumber += 1
        let snapshot = Snapshot(name: label, scene: (customScene ?? shownScene).clamped())
        snapshots.append(snapshot)
        return snapshot
    }

    func removeSnapshot(id: Snapshot.ID) {
        snapshots.removeAll { $0.id == id }
    }

    func clearSnapshots() {
        snapshots.removeAll()
    }

    /// Jumps back to a pinned snapshot (scene + camera) as one undo step, keeping `fileURL` intact
    /// and returning the mixer slider to A so the exact snapshot shows.
    func loadSnapshot(_ snapshot: Snapshot) {
        pause()
        cancelGroundProbe()
        movingCamera = nil
        movingLighting = nil
        movingPlacement = nil
        let clamped = snapshot.scene.clamped()
        var next = document.editing(clamped, at: currentTime)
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
        movingCamera = nil
        movingLighting = nil
        movingPlacement = nil
        let sceneA = a.scene.clamped()
        let sceneB = b.scene.clamped()
        var next = document.editing(sceneA, at: currentTime)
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
        showsMixer = true
        applyDocument(next, actionName: "Add Snapshot to Timeline")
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
