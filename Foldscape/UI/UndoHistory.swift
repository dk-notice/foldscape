import Foundation

/// Lightweight linear undo/redo history synchronized with the window's `UndoManager`.
/// Stores only action labels (no duplicate `SceneDocument` copies); jumping to any entry drives
/// `UndoManager.undo()` / `redo()` step by step so `⌘Z`, `⇧⌘Z`, `Edit → Undo`, file URL tracking,
/// and camera-fallback undo all stay 100% consistent.
nonisolated struct UndoHistory: Equatable, Sendable {
    struct Entry: Identifiable, Equatable, Sendable {
        let id: UUID
        var actionName: String
        let isInitial: Bool
    }

    private(set) var entries: [Entry]
    private(set) var currentIndex: Int

    init() {
        entries = [Entry(id: UUID(), actionName: "Initial Scene", isInitial: true)]
        currentIndex = 0
    }

    var canUndo: Bool { currentIndex > 0 }
    var canRedo: Bool { currentIndex + 1 < entries.count }
    var undoCount: Int { currentIndex }
    var redoCount: Int { max(0, entries.count - 1 - currentIndex) }

    /// Records a newly registered forward edit. If `replacingCurrentGroup` is true (a second
    /// registration inside the same open `UndoManager` group), updates the active entry's label
    /// instead of pushing a duplicate row. Trims oldest entries when `maxLevels > 0` matches
    /// `UndoManager.levelsOfUndo`.
    mutating func record(actionName: String, replacingCurrentGroup: Bool, maxLevels: Int = 0) {
        let label = actionName.isEmpty ? "Edit" : actionName
        if replacingCurrentGroup, currentIndex > 0, entries.indices.contains(currentIndex) {
            entries[currentIndex].actionName = label
            return
        }
        if currentIndex + 1 < entries.count {
            entries.removeSubrange((currentIndex + 1)..<entries.count)
        }
        entries.append(Entry(id: UUID(), actionName: label, isInitial: false))
        currentIndex = entries.count - 1
        if maxLevels > 0, entries.count > maxLevels + 1 {
            let dropCount = entries.count - (maxLevels + 1)
            entries.removeFirst(dropCount)
            currentIndex = max(0, currentIndex - dropCount)
        }
    }

    mutating func didUndo() {
        if currentIndex > 0 { currentIndex -= 1 }
    }

    mutating func didRedo() {
        if currentIndex + 1 < entries.count { currentIndex += 1 }
    }

    mutating func reset() {
        entries = [Entry(id: UUID(), actionName: "Initial Scene", isInitial: true)]
        currentIndex = 0
    }
}
