import Foundation
import Observation

/// What the Studio Drawer and the Pins strip work from: the preset lists and the folder they are
/// read from, this session's pinned snapshots, and the choices of the 3×3 Variations grid. None of
/// it is saved in a scene file or undone. `AppState` holds one as `studio` (step 68a-1a).
///
/// It knows nothing of the scene: what a preset, a pin or a variation does to the scene (loading
/// it, mixing it, keying it) is `AppState`'s job (`AppState+Studio`).
@Observable
final class StudioState {
    /// 3×3 Variations & Scoped Mutate viewing choices (not saved in scene files).
    var variationsScope = Mutation.Scope.shape
    var mutationStrength = Mutation.Strength.gentle
    /// What the Mutate bar on Color and Surface changes: all of the surface, or its colors or its
    /// finish alone (step 70c). Opening Variations from there starts the grid on it.
    var surfaceMutationScope = Mutation.Scope.surface
    var variationsSeed: UInt64 = 1
    /// Ephemeral pinned visual snapshots (`⌘B`) for this session (step 51a; not saved in files).
    var snapshots: [Snapshot] = []
    @ObservationIgnored var nextSnapshotNumber = 1
    @ObservationIgnored private var studioSeedCounter: UInt64 = UInt64(Date().timeIntervalSinceReferenceDate * 1000)

    var builtInPresets: [Preset] = []
    var userPresets: [Preset] = []
    @ObservationIgnored let presetLibrary: PresetLibrary
    @ObservationIgnored private var presetFolderWatcher: PresetFolderWatcher?
    @ObservationIgnored private var presetRetryTask: Task<Void, Never>?
    /// Delay before a single follow-up retry when a folder-watcher reload encounters an unreadable
    /// `.json` file (e.g. still being written by Finder). Overridable in tests.
    @ObservationIgnored var presetRetryDelay: Duration = .milliseconds(500)
    /// Test hook invoked right after `presetFolderWatcher` reloads user presets (and after a retry).
    @ObservationIgnored var onPresetFolderChange: (() -> Void)?

    init(presetLibrary: PresetLibrary) {
        self.presetLibrary = presetLibrary
        reloadPresets()
        presetFolderWatcher = PresetFolderWatcher(folder: presetLibrary.userFolder) { [weak self] in
            self?.reloadUserPresets(retryUnreadable: true)
            self?.onPresetFolderChange?()
        }
        presetFolderWatcher?.start()
    }

    isolated deinit {
        presetRetryTask?.cancel()
        presetFolderWatcher?.stop()
    }

    func reloadPresets() {
        let nextBuiltIn = presetLibrary.builtInPresets()
        if builtInPresets != nextBuiltIn { builtInPresets = nextBuiltIn }
        reloadUserPresets()
    }

    /// Refreshes only the user presets folder (without re-parsing built-in presets). When
    /// `retryUnreadable` is true and a `.json` file fails to decode (for example, mid-write in
    /// Finder), schedules one follow-up reload after `presetRetryDelay`.
    func reloadUserPresets(retryUnreadable: Bool = false) {
        presetRetryTask?.cancel()
        presetRetryTask = nil
        let loaded = presetLibrary.loadUserPresets()
        if userPresets != loaded.presets { userPresets = loaded.presets }
        presetFolderWatcher?.start()
        if retryUnreadable && loaded.unreadableCount > 0 {
            let delay = presetRetryDelay
            presetRetryTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self else { return }
                self.reloadUserPresets(retryUnreadable: false)
                self.onPresetFolderChange?()
            }
        }
    }

    /// The built-in or user preset called `name`, whatever its capitals.
    func preset(named name: String) -> Preset? {
        let needle = name.lowercased()
        return (builtInPresets + userPresets).first { $0.name.lowercased() == needle }
    }

    /// Saves `scene` as a user preset and, once the save worked, refreshes `userPresets`. Throws
    /// `PresetLibrary.LibraryError.alreadyExists` unless `replace` is set, leaving the list as it was.
    func saveUserPreset(_ scene: SceneModel, named name: String, replace: Bool = false) throws {
        try presetLibrary.saveUserPreset(scene, named: name, replace: replace)
        reloadUserPresets()
    }

    /// Renames a saved user preset and refreshes `userPresets` (even on error, so externally
    /// deleted presets disappear instead of lingering as ghosts).
    @discardableResult
    func renameUserPreset(named currentName: String, to proposedName: String) throws -> String {
        defer { reloadUserPresets() }
        return try presetLibrary.renameUserPreset(named: currentName, to: proposedName)
    }

    /// Moves a saved user preset to the Trash and refreshes `userPresets`. If the file was already
    /// removed externally (e.g. in Finder), refreshes cleanly without reporting an error.
    func deleteUserPreset(named name: String) throws {
        defer { reloadUserPresets() }
        do {
            try presetLibrary.deleteUserPreset(named: name)
        } catch PresetLibrary.LibraryError.notFound {}
    }

    func rerollVariations() {
        variationsSeed = nextStudioSeed()
    }

    func nextStudioSeed() -> UInt64 {
        studioSeedCounter &+= 1
        return studioSeedCounter &* 0x9E37_79B9_7F4A_7C15 ^ 0xD1B5_4A32_D192_ED03
    }
}
