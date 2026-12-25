import AppKit
import SwiftUI

/// The divider a side panel is resized by (the Inspector's leading edge, the Studio Drawer's
/// trailing one): a 7 pt strip over the line that shows the resize cursor, reports a drag, and
/// resets the width on a double-click.
///
/// The panel owns the width arithmetic and the live translation, a `@GestureState` of its own
/// that it reads to lay itself out and passes here: live drag state stays out of `@Observable`
/// `AppState`, so resizing never invalidates the whole window per pixel, and a cancelled drag
/// resets by itself.
struct PanelResizeHandle: View {
    /// The panel's live drag translation; nil while no drag is on.
    let translation: GestureState<CGFloat?>
    let help: String
    /// The drag's first movement: the panel remembers the width it started from.
    let onBegan: () -> Void
    /// The drag's release, with its whole translation: the panel stores the new width.
    let onEnded: (CGFloat) -> Void
    /// A double-click: back to the default width.
    let onReset: () -> Void

    @State private var isHovering = false
    @State private var isShowingCursor = false

    var body: some View {
        Divider()
            .overlay {
                Color.clear
                    .frame(width: 7)
                    .contentShape(.rect)
                    .onHover { hovering in
                        isHovering = hovering
                        syncCursor()
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating(translation) { value, translation, _ in
                                translation = value.translation.width
                            }
                            .onChanged { _ in
                                onBegan()
                                syncCursor()
                            }
                            .onEnded { value in
                                onEnded(value.translation.width)
                                syncCursor()
                            }
                    )
                    .onTapGesture(count: 2, perform: onReset)
                    .help(help)
            }
            .onChange(of: translation.wrappedValue == nil) { syncCursor() }
            .onDisappear {
                isHovering = false
                if isShowingCursor {
                    isShowingCursor = false
                    NSCursor.pop()
                }
            }
    }

    /// The resize cursor shows while the pointer is over the strip or a drag is on. Pushed and
    /// popped once each, whatever order hover and drag end in.
    private func syncCursor() {
        let wantsCursor = isHovering || translation.wrappedValue != nil
        guard wantsCursor != isShowingCursor else { return }
        isShowingCursor = wantsCursor
        if wantsCursor {
            NSCursor.resizeLeftRight.push()
        } else {
            NSCursor.pop()
        }
    }
}
