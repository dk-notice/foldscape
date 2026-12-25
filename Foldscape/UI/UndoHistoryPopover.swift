import SwiftUI

/// Collapsible toolbar popover (`⌥⌘Z`) listing recorded undo/redo states chronologically from
/// `Initial Scene` to the latest edit. Clicking any row jumps straight to that state while keeping
/// the popover open so you can compare states live on the canvas.
struct UndoHistoryPopover: View {
    @Bindable var state: AppState

    var body: some View {
        let history = state.undoHistory
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text("History")
                    .font(.headline)
                if history.entries.count > 1 {
                    Text("\(history.undoCount) / \(history.entries.count - 1)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Undo", systemImage: "arrow.uturn.backward") {
                    FileMenu.afterEditing { state.jumpToUndoHistory(index: state.undoHistory.currentIndex - 1) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!history.canUndo)
                .help("Step back one state (⌘Z).")

                Button("Redo", systemImage: "arrow.uturn.forward") {
                    FileMenu.afterEditing { state.jumpToUndoHistory(index: state.undoHistory.currentIndex + 1) }
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!history.canRedo)
                .help("Step forward one state (⇧⌘Z).")
            }

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(history.entries.enumerated()), id: \.element.id) { index, entry in
                            historyRow(entry: entry, index: index, currentIndex: history.currentIndex)
                                .id(entry.id)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(minHeight: 72, maxHeight: 280)
                .onAppear {
                    if history.entries.indices.contains(history.currentIndex) {
                        proxy.scrollTo(history.entries[history.currentIndex].id, anchor: .center)
                    }
                }
                .onChange(of: history.currentIndex) { _, newIndex in
                    if history.entries.indices.contains(newIndex) {
                        withAnimation(.easeOut(duration: 0.15)) {
                            proxy.scrollTo(history.entries[newIndex].id, anchor: .center)
                        }
                    }
                }
            }

            if history.entries.count == 1 {
                Text("Edits appear here so you can jump back to any state in one click.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(width: 268)
        .preferredColorScheme(state.workspace.windowAppearance.colorScheme)
    }

    private func historyRow(entry: UndoHistory.Entry, index: Int, currentIndex: Int) -> some View {
        let isCurrent = index == currentIndex
        let isFuture = index > currentIndex
        return Button {
            FileMenu.afterEditing { state.jumpToUndoHistory(index: index) }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(isFuture ? 0.18 : 0.42)))
                    .frame(width: isCurrent ? 6 : 4.5, height: isCurrent ? 6 : 4.5)
                    .frame(width: 8)

                Text(entry.actionName)
                    .font(.callout.weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? .primary : (isFuture ? .tertiary : .secondary))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)

                if isCurrent {
                    Text("Now")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.primary.opacity(0.1), in: .capsule)
                } else {
                    Text("\(index)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(isFuture ? .quaternary : .tertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background {
                if isCurrent {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.primary.opacity(0.12))
                }
            }
            .contentShape(.rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(entry.actionName)
        .accessibilityValue(isCurrent ? "Current state" : (isFuture ? "Redo state \(index)" : "Undo state \(index)"))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .help(isCurrent
              ? "Current state."
              : (isFuture ? "Jump forward to \(entry.actionName)." : "Jump back to \(entry.actionName)."))
    }
}
