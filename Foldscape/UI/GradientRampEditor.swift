import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Direct-manipulation gradient ramp editor (step 70b-1):
/// - Click the gradient bar to insert a stop (up to 8, initialized to the ramp's color and glow there).
/// - Drag a stop pin sideways to reposition it (Option for 10× fine control; crosses neighbors cleanly).
/// - Drag a stop pin downward off the bar to remove it (down to 2 stops).
/// - Click a stop pin to edit its color, exact position (%), emission, or duplicate/remove it.
/// - Drag a midpoint diamond above the bar to widen or narrow a band; double-click to reset to 50%.
/// - Drop an image file directly onto the bar for Photo Palette Drop.
/// - Rest the pointer on a stop pin, or drag it, to light up on the fractal the part that stop
///   colors (step 70b-2, `ViewportState.highlightedStop`).
///
/// Every drag runs in a fixed named coordinate space on the outer container (never a moving handle's
/// own frame), uses incremental horizontal deltas so toggling Option mid-drag never jumps, places
/// handles with `.offset` rather than `.position` (keeping accessibility frames compact), hosts one
/// shared stop popover so crossing a neighbor via the Position slider never dismisses it mid-drag,
/// and brackets each drag in one undo step with `EditDrag`.
struct GradientRampEditor: View {
    let state: AppState
    @Binding var isDroppingPhoto: Bool
    let onPhotoDrop: ([NSItemProvider]) -> Bool
    let onDrag: (String) -> (Bool) -> Void

    /// Horizontal inset on both ends so pins at 0% and 100% stay inside the panel without clipping.
    static let barInset: CGFloat = 8
    static let diamondTrackHeight: CGFloat = 13
    static let barHeight: CGFloat = 26
    private static let pinTrackHeight: CGFloat = 22
    private static let totalHeight: CGFloat = diamondTrackHeight + barHeight + pinTrackHeight
    private static let clickSlop: CGFloat = 3
    private static let tearOffDistance: CGFloat = 26
    private static let trackSpace = "gradientRampTrack"
    private static let barSlices = 128

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlRegister) private var controlRegister
    @State private var editingStopIndex: Int?
    @State private var registeredPopoverSection: String?
    @State private var hoveredStopIndex: Int?
    @State private var hoveredMidpointIndex: Int?
    @State private var drag = DragSession()
    @GestureState private var pinGestureLive = false
    @GestureState private var midpointGestureLive = false
    @State private var pendingTearOffIndex: Int?
    @State private var activeGuideU: Double?

    /// Mutable drag bookkeeping kept out of SwiftUI observation so mouse-rate drags redraw only
    /// when the scene itself changes.
    private final class DragSession {
        var active = false
        var serial = 0
        var hasMoved = false
        var startLocation = CGPoint.zero
        var lastX: CGFloat = 0
        var currentStopIndex = 0
        var runningPosition = 0.0
        /// The stop whose editor was open at the press, to find the pressed pin again if a
        /// Position typed there lands during the wait and moves that stop.
        var editedStopAtPress: Int?
        var currentMidpointIndex = 0
        var runningMidpoint = 0.5
        var segmentSpan = 1.0
        var pendingTearOff = false
        var actionName = "Edit Gradient"
        var pendingApply: (() -> Void)?
        var edit = EditDrag()
    }

    /// Geometry of one visible midpoint diamond between two stops (or across the Wrap seam).
    struct MidpointHandle: Identifiable, Equatable {
        let segmentIndex: Int
        let nextIndex: Int
        /// Normalized x coordinate along the bar (`0…1`).
        let u: Double
        /// Segment width in normalized ramp units (`> 0`).
        let span: Double
        let midpoint: Double

        var id: Int { segmentIndex }
    }

    /// Computes visible midpoint diamonds for `material` (skipping zero-width/nearly-coincident segments).
    static func midpointHandles(for material: Material) -> [MidpointHandle] {
        let m = material.clamped()
        let count = m.gradientCount
        var handles: [MidpointHandle] = []
        for i in 0..<(count - 1) {
            let span = m.gradientPositions[i + 1] - m.gradientPositions[i]
            guard span > 0.02 else { continue }
            let mid = m.gradientMidpoints[i]
            let u = (m.gradientPositions[i] + span * mid).clamped(to: 0...1)
            handles.append(MidpointHandle(segmentIndex: i, nextIndex: i + 1, u: u, span: span, midpoint: mid))
        }
        if !m.gradientClamp {
            let wrapSpan = (m.gradientPositions[0] + 1.0) - m.gradientPositions[count - 1]
            if wrapSpan > 0.02 {
                let mid = m.gradientMidpoints[count - 1]
                let raw = m.gradientPositions[count - 1] + wrapSpan * mid
                let u = (raw >= 1.0 ? raw - 1.0 : raw).clamped(to: 0...1)
                handles.append(MidpointHandle(segmentIndex: count - 1, nextIndex: 0, u: u, span: wrapSpan, midpoint: mid))
            }
        }
        return handles
    }

    private static let pinWidth: CGFloat = 18

    /// Where the pin of a stop at `position` (0…1 along the bar) sits in the track: where it is
    /// drawn, and where a release counts as on it.
    static func pinFrame(at position: Double, barWidth: CGFloat) -> CGRect {
        CGRect(x: barInset + CGFloat(position) * barWidth - pinWidth / 2,
               y: diamondTrackHeight + barHeight - 2,
               width: pinWidth, height: pinTrackHeight)
    }

    /// Where the stop that was at `index` is now, when the stop being edited went from `from`
    /// to `to` meanwhile. A Position typed in a stop's editor lands a turn after the click or
    /// press that ends the typing, and can carry that stop past its neighbors
    /// (`Material.moveGradientStopPosition`): what the click was aimed at is then one place
    /// along. Nil for either: no editor was open, or it has closed, and nothing moved.
    static func index(_ index: Int, afterEditedStopMovedFrom from: Int?, to: Int?) -> Int {
        guard let from, let to, from != to else { return index }
        if index == from { return to }
        if from < index && index <= to { return index - 1 }
        if to <= index && index < from { return index + 1 }
        return index
    }

    var body: some View {
        let material = state.scene.material.clamped()
        let count = material.gradientCount
        let diamonds = Self.midpointHandles(for: material)
        let activePopoverIndex = editingStopIndex.flatMap { $0 < count ? $0 : nil }
        let popoverPresented = Binding<Bool>(
            get: { activePopoverIndex != nil },
            set: { open in if !open { editingStopIndex = nil } }
        )

        GeometryReader { geo in
            let barWidth = max(geo.size.width - Self.barInset * 2, 1)
            let popoverAnchorX = Self.barInset
                + CGFloat(activePopoverIndex.map { material.gradientPositions[$0] } ?? 0.5) * barWidth

            ZStack(alignment: .topLeading) {
                // 1. Midpoint diamond track (top)
                ForEach(diamonds) { handle in
                    midpointDiamond(handle, barWidth: barWidth)
                        .offset(x: Self.barInset + CGFloat(handle.u) * barWidth - 7, y: 0)
                }

                // 2. Gradient preview bar (middle) — click to add a stop, drop photo to extract palette
                gradientBar(material: material, width: barWidth)
                    .offset(x: Self.barInset, y: Self.diamondTrackHeight)

                // 3. Draggable stop pins (bottom)
                ForEach(0..<count, id: \.self) { index in
                    let frame = Self.pinFrame(at: material.gradientPositions[index], barWidth: barWidth)
                    stopPin(index: index, material: material, count: count, barWidth: barWidth)
                        .offset(x: frame.minX, y: frame.minY)
                }

                // 4. Single shared popover anchor following the active stop pin so dragging the
                //    popover's Position slider past a neighbor updates `editingStopIndex` in place
                //    without destroying the popover or splitting the undo step.
                Color.clear
                    .frame(width: 1, height: Self.pinTrackHeight)
                    .allowsHitTesting(false)
                    .offset(x: popoverAnchorX, y: Self.diamondTrackHeight + Self.barHeight - 2)
                    .popover(isPresented: popoverPresented, arrowEdge: .leading) {
                        if let idx = activePopoverIndex {
                            stopEditorPopover(index: idx, material: material, count: count)
                        }
                    }
            }
            .coordinateSpace(name: Self.trackSpace)
        }
        .frame(height: Self.totalHeight)
        .onChange(of: count) { oldCount, newCount in
            if let editing = editingStopIndex, editing >= newCount {
                editingStopIndex = nil
            }
            // A pin that goes away under the pointer (torn off, removed, undone) never says the
            // pointer left it, and its number now belongs to a neighbor: nothing is hovered
            // until the pointer next enters a pin. A stop the eyedropper just added is lit by
            // `pickGradientStop`, with the pointer on the picture and no pin hovered: that one
            // stays lit (it was wiped here until the 2026-12-30 batch-end review).
            if newCount < oldCount || hoveredStopIndex != nil {
                state.viewport.highlightedStop = nil
            }
            hoveredStopIndex = nil
        }
        .onChange(of: hoveredStopIndex) { _, hovered in
            // A drag keeps its stop lit while the pointer runs ahead of the pin.
            if hovered != nil || !drag.active { state.viewport.highlightedStop = hovered }
        }
        .onChange(of: editingStopIndex) { _, newIndex in
            // Only a closing popover clears its controls. One that turns to another stop (its
            // Position crossed a neighbor, or another pin was pressed) stays mounted, and its
            // controls rename themselves on the redraw (`updateIfPresent`); removed here, they
            // would never come back, because `onAppear` doesn't run again.
            if newIndex == nil, let old = registeredPopoverSection {
                controlRegister?.removeSection(old)
            }
            registeredPopoverSection = newIndex.map { "Gradient Color \($0 + 1)" }
        }
        .onChange(of: pinGestureLive) { _, live in
            if !live { scheduleGestureCancellationCheck() }
        }
        .onChange(of: midpointGestureLive) { _, live in
            if !live { scheduleGestureCancellationCheck() }
        }
        .onDisappear {
            if let old = registeredPopoverSection {
                controlRegister?.removeSection(old)
                registeredPopoverSection = nil
            }
            state.viewport.highlightedStop = nil
            finishDisappearedDrag()
        }
    }

    // MARK: Gradient bar

    private func gradientBar(material: Material, width: CGFloat) -> some View {
        let ramp = GradientRamp(material)
        return Canvas { context, size in
            let sliceWidth = size.width / CGFloat(Self.barSlices)
            for slice in 0..<Self.barSlices {
                let c = ramp.colour(at: (Double(slice) + 0.5) / Double(Self.barSlices))
                let rect = CGRect(x: CGFloat(slice) * sliceWidth, y: 0, width: sliceWidth + 0.5, height: size.height)
                context.fill(Path(rect), with: .color(Color(.sRGBLinear, red: c.x, green: c.y, blue: c.z)))
            }
            if let guideU = activeGuideU {
                let gx = CGFloat(guideU) * size.width
                var line = Path()
                line.move(to: CGPoint(x: gx, y: 0))
                line.addLine(to: CGPoint(x: gx, y: size.height))
                context.stroke(line, with: .color(.black.opacity(0.6)), lineWidth: 2.5)
                context.stroke(line, with: .color(.white.opacity(0.95)), lineWidth: 1)
            }
        }
        .frame(width: width, height: Self.barHeight)
        .clipShape(.rect(cornerRadius: 4))
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(isDroppingPhoto ? Color.accentColor : Color.secondary.opacity(0.55),
                              lineWidth: isDroppingPhoto ? 2 : 1)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isDroppingPhoto ? Color.accentColor.opacity(0.22) : .clear)
                )
        }
        .contentShape(.rect(cornerRadius: 4))
        .gesture(
            SpatialTapGesture(count: 1).onEnded { value in
                let u = (Double(value.location.x) / Double(width)).clamped(to: Material.gradientPositionRange)
                FileMenu.afterEditing {
                    if state.scene.material.clamped().gradientCount >= Material.gradientCountRange.upperBound {
                        state.viewport.showNotice("Maximum \(Material.gradientCountRange.upperBound) gradient colors",
                                                  duration: .seconds(2))
                        return
                    }
                    state.change(\.material, actionName: "Add Gradient Color") {
                        _ = $0.insertGradientStop(at: u)
                    }
                }
            }
        )
        .onDrop(of: [.fileURL, .image], isTargeted: $isDroppingPhoto, perform: onPhotoDrop)
        .contextMenu {
            Button("Distribute Stops Evenly") {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Distribute Gradient Stops") {
                        $0.distributeGradientStopsEvenly()
                    }
                }
            }
            Button("Reset Midpoints") {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Reset Gradient Midpoints") {
                        $0.resetGradientMidpoints()
                    }
                }
            }
            Divider()
            Button("Reverse Gradient") {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Reverse Gradient") {
                        $0.reverseGradient()
                    }
                }
            }
        }
        .help("Click anywhere on the ramp to add a color stop (up to \(Material.gradientCountRange.upperBound)). Drop an image file here to extract a 3D-safe Oklab palette.")
        .accessibilityLabel("Gradient ramp")
    }

    // MARK: Midpoint diamonds

    private func midpointDiamond(_ handle: MidpointHandle, barWidth: CGFloat) -> some View {
        let isHighlighted = hoveredMidpointIndex == handle.segmentIndex
        let percent = Int((handle.midpoint * 100).rounded())
        return ZStack {
            Rectangle()
                .fill(isHighlighted ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.primary.opacity(0.65)))
                .overlay {
                    Rectangle().strokeBorder(.black.opacity(0.55), lineWidth: 0.75)
                }
                .frame(width: 6, height: 6)
                .rotationEffect(.degrees(45))
        }
        .frame(width: 14, height: Self.diamondTrackHeight)
        .contentShape(.rect)
        .onHover { hovering in
            if hovering {
                hoveredMidpointIndex = handle.segmentIndex
            } else if hoveredMidpointIndex == handle.segmentIndex {
                hoveredMidpointIndex = nil
            }
        }
        .gesture(
            TapGesture(count: 2).onEnded {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Reset Gradient Midpoint") {
                        $0.setGradientMidpoint(at: handle.segmentIndex, to: 0.5)
                    }
                }
            }
            .exclusively(before:
                DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.trackSpace))
                    .updating($midpointGestureLive) { _, live, _ in live = true }
                    .onChanged { value in
                        if !drag.active {
                            drag.active = true
                            drag.serial &+= 1
                            drag.hasMoved = true
                            drag.actionName = "Adjust Gradient Midpoint"
                            drag.startLocation = value.startLocation
                            drag.lastX = value.startLocation.x
                            drag.currentMidpointIndex = handle.segmentIndex
                            drag.runningMidpoint = handle.midpoint
                            drag.segmentSpan = max(handle.span, 0.02)
                        }
                        let stepX = Double(value.location.x - drag.lastX)
                        drag.lastX = value.location.x
                        let fine = NSEvent.modifierFlags.contains(.option) ? 0.1 : 1.0
                        let deltaMid = ((stepX / Double(barWidth)) * fine) / drag.segmentSpan
                        drag.runningMidpoint = (drag.runningMidpoint + deltaMid)
                            .clamped(to: Material.gradientMidpointRange)
                        // Read when applied: after typing, `prepare` restarts the running value
                        // from the number just typed, and a target taken before that is the old one.
                        let apply: () -> Void = {
                            let targetMid = drag.runningMidpoint
                            state.change(\.material, actionName: "Adjust Gradient Midpoint") {
                                $0.setGradientMidpoint(at: drag.currentMidpointIndex, to: targetMid)
                            }
                            let m = state.scene.material.clamped()
                            let pStart = m.gradientPositions[drag.currentMidpointIndex]
                            let raw = pStart + drag.segmentSpan * targetMid
                            activeGuideU = raw >= 1.0 ? raw - 1.0 : raw
                        }
                        handleDragMove(prepare: {
                            let fresh = state.scene.material.clamped().gradientMidpoints[drag.currentMidpointIndex]
                            drag.runningMidpoint = (fresh + deltaMid).clamped(to: Material.gradientMidpointRange)
                        }, apply: apply)
                    }
                    .onEnded { _ in
                        drag.active = false
                        drag.hasMoved = false
                        activeGuideU = nil
                        if drag.edit.gestureEnded() {
                            state.endEditDrag(actionName: drag.actionName)
                        }
                    }
            )
        )
        .help("Midpoint between colors \(handle.segmentIndex + 1) and \(handle.nextIndex + 1) (\(percent)%). Drag to widen or narrow a band; Option-drag for fine control; double-click to reset.")
        .accessibilityLabel("Midpoint \(handle.segmentIndex + 1)")
    }

    // MARK: Stop pins

    private func stopPin(index: Int, material: Material, count: Int, barWidth: CGFloat) -> some View {
        let colour = material.gradientColours[index]
        let emission = material.gradientEmissions[index]
        let position = material.gradientPositions[index]
        let title = "Gradient Color \(index + 1)"
        let actionName = "Change \(title)"
        let isEditing = editingStopIndex == index
        let isHovered = hoveredStopIndex == index
        let isPendingRemove = pendingTearOffIndex == index
        let percent = Int((position * 100).rounded())
        let actions = stopActions(index: index, count: count)

        return VStack(spacing: 0) {
            // Upward pointer triangle touching the gradient bar
            PinTip()
                .fill(isEditing || isHovered ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.primary.opacity(0.75)))
                .frame(width: 7, height: 4)
            // Swatch body
            RoundedRectangle(cornerRadius: 3)
                .fill(Color(.sRGBLinear, red: colour.x, green: colour.y, blue: colour.z))
                .frame(width: 13, height: 13)
                .overlay {
                    RoundedRectangle(cornerRadius: 3)
                        .strokeBorder(
                            isPendingRemove ? AnyShapeStyle(Color.red)
                                : (isEditing || isHovered ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.primary.opacity(0.55))),
                            lineWidth: isEditing || isHovered || isPendingRemove ? 1.5 : 0.9
                        )
                }
                .overlay(alignment: .bottomTrailing) {
                    if emission > 0 && !isPendingRemove {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 6, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(radius: 1)
                            .padding(1)
                    }
                }
                .overlay {
                    if isPendingRemove {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.8), radius: 1)
                    }
                }
        }
        .opacity(isPendingRemove ? 0.45 : 1)
        .scaleEffect(isPendingRemove ? 0.85 : 1)
        .frame(width: Self.pinWidth, height: Self.pinTrackHeight, alignment: .top)
        .contentShape(.rect)
        .onHover { hovering in
            if hovering {
                hoveredStopIndex = index
            } else if hoveredStopIndex == index {
                hoveredStopIndex = nil
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.trackSpace))
                .updating($pinGestureLive) { _, live, _ in live = true }
                .onChanged { value in
                    if !drag.active {
                        drag.active = true
                        drag.serial &+= 1
                        drag.hasMoved = false
                        drag.startLocation = value.startLocation
                        drag.lastX = value.startLocation.x
                        drag.currentStopIndex = index
                        drag.editedStopAtPress = editingStopIndex
                        drag.runningPosition = position
                        drag.pendingTearOff = false
                    }
                    let dxTotal = value.location.x - drag.startLocation.x
                    let dyTotal = value.location.y - drag.startLocation.y
                    if !drag.hasMoved {
                        guard hypot(dxTotal, dyTotal) >= Self.clickSlop else { return }
                        drag.hasMoved = true
                        drag.actionName = "Move Gradient Color"
                        drag.lastX = drag.startLocation.x
                    }
                    // Track tear-off state immediately (even while waiting a turn for a typed
                    // number) so a quick tear-off started while typing still removes on release.
                    let canRemove = state.scene.material.clamped().gradientCount > Material.gradientCountRange.lowerBound
                    let wantsTearOff = canRemove && dyTotal > Self.tearOffDistance
                    drag.pendingTearOff = wantsTearOff
                    if pendingTearOffIndex != (wantsTearOff ? drag.currentStopIndex : nil) {
                        pendingTearOffIndex = wantsTearOff ? drag.currentStopIndex : nil
                    }
                    let stepX = Double(value.location.x - drag.lastX)
                    drag.lastX = value.location.x
                    let fine = NSEvent.modifierFlags.contains(.option) ? 0.1 : 1.0
                    let deltaPos = (stepX / Double(barWidth)) * fine
                    drag.runningPosition = (drag.runningPosition + deltaPos)
                        .clamped(to: Material.gradientPositionRange)
                    // Read when applied, as the midpoint's is.
                    let apply: () -> Void = {
                        let targetPos = drag.runningPosition
                        if !drag.pendingTearOff {
                            var updatedIndex = drag.currentStopIndex
                            state.change(\.material, actionName: "Move Gradient Color") {
                                updatedIndex = $0.moveGradientStopPosition(from: drag.currentStopIndex, to: targetPos)
                            }
                            drag.currentStopIndex = updatedIndex
                            activeGuideU = targetPos
                            // Lit by the stop's number: follow it when it passes a neighbor.
                            state.viewport.highlightedStop = updatedIndex
                        } else {
                            activeGuideU = nil
                        }
                    }
                    handleDragMove(prepare: {
                        // Once per drag, before its step opens: the pin pressed, found again.
                        drag.currentStopIndex = Self.index(drag.currentStopIndex,
                                                           afterEditedStopMovedFrom: drag.editedStopAtPress,
                                                           to: editingStopIndex)
                        drag.editedStopAtPress = editingStopIndex
                        let fresh = state.scene.material.clamped().gradientPositions[drag.currentStopIndex]
                        drag.runningPosition = (fresh + deltaPos).clamped(to: Material.gradientPositionRange)
                    }, apply: apply)
                }
                .onEnded { value in
                    let wasClick = !drag.hasMoved
                    // Not after an undo dropped the drag: letting go removes nothing then.
                    let tearOff = drag.pendingTearOff && !drag.edit.isDropped(drops: DroppedEditDrags.count)
                    let finalIndex = drag.currentStopIndex
                    if !wasClick && !tearOff {
                        // No pin hears the pointer enter or leave during a drag, so the hovered
                        // number is still the one the pin had at the press: past a neighbor,
                        // that is the neighbor's, which stayed lit until the mouse next moved.
                        let positions = state.scene.material.clamped().gradientPositions
                        let isOnPin = positions.indices.contains(finalIndex)
                            && Self.pinFrame(at: positions[finalIndex], barWidth: barWidth).contains(value.location)
                        hoveredStopIndex = isOnPin ? finalIndex : nil
                    }
                    pointerLetGo()
                    if wasClick {
                        FileMenu.afterEditing {
                            editingStopIndex = (editingStopIndex == index ? nil : index)
                        }
                    } else if tearOff {
                        drag.actionName = "Remove Gradient Color"
                        let removeAction: () -> Void = {
                            state.change(\.material, actionName: "Remove Gradient Color \(finalIndex + 1)") {
                                _ = $0.removeGradientStop(at: finalIndex)
                            }
                        }
                        if drag.edit.isWaitingForTyping {
                            drag.pendingApply = removeAction
                            _ = drag.edit.gestureEnded()
                        } else {
                            removeAction()
                            if drag.edit.gestureEnded() {
                                state.endEditDrag(actionName: drag.actionName)
                            }
                        }
                    } else if drag.edit.gestureEnded() {
                        state.endEditDrag(actionName: drag.actionName)
                    }
                }
        )
        .contextMenu {
            Button("Edit Color…") {
                FileMenu.afterEditing { editingStopIndex = index }
            }
            Divider()
            Button("Move Left", action: actions.moveLeft)
                .disabled(!actions.canMoveLeft)
            Button("Move Right", action: actions.moveRight)
                .disabled(!actions.canMoveRight)
            Button("Duplicate Stop") { actions.duplicate?() }
                .disabled(!actions.canDuplicate)
            Divider()
            Button("Remove Stop", role: .destructive, action: actions.remove)
                .disabled(!actions.canRemove)
        }
        .control(title, .colour(value: colour, set: { [onDrag] newValue in
            FileMenu.afterEditing {
                let drag = onDrag(actionName)
                drag(true)
                setStopColour(index, to: newValue)
                drag(false)
            }
        }, openEditor: {
            editingStopIndex = (editingStopIndex == index ? nil : index)
        }))
        .help("\(title) at \(percent)%. Drag sideways to move (Option: fine), drag down off the bar to remove, or click to edit color, position, and glow.")
        .accessibilityLabel(title)
    }

    // MARK: Shared stop popover

    private func stopEditorPopover(index: Int, material: Material, count: Int) -> some View {
        let title = "Gradient Color \(index + 1)"
        let actionName = "Change \(title)"
        return ColourEditorPopover(
            label: title,
            colour: material.gradientColours[index],
            set: { setStopColour(index, to: $0) },
            onDrag: onDrag(actionName),
            position: ColourSwatch.PositionEditing(
                value: material.gradientPositions[index],
                set: { newPos in
                    var updated = index
                    state.change(\.material, actionName: "Move \(title)") {
                        updated = $0.moveGradientStopPosition(from: index, to: newPos)
                    }
                    if editingStopIndex == index { editingStopIndex = updated }
                },
                onDrag: onDrag("Move \(title)")
            ),
            emission: ColourSwatch.EmissionEditing(
                value: material.gradientEmissions[index],
                set: { newValue in
                    state.change(\.material, actionName: "Change \(title) Emission") {
                        $0 = $0.clamped()
                        guard index < $0.gradientCount else { return }
                        $0.gradientEmissions[index] = newValue.clamped(to: Material.emissionRange)
                    }
                },
                onDrag: onDrag("Change \(title) Emission")
            ),
            stopActions: stopActions(index: index, count: count),
            close: { editingStopIndex = nil }
        )
        .preferredColorScheme(colorScheme)
        .environment(\.controlRegister, controlRegister)
        .environment(\.controlSection, title)
        .environment(\.controlIsInRows, false)
        .environment(\.controlIsInPopover, true)
    }

    /// One stop's colour, as its pin's control and its editor set it.
    private func setStopColour(_ index: Int, to colour: SIMD3<Double>) {
        state.change(\.material, actionName: "Change Gradient Color \(index + 1)") {
            $0 = $0.clamped()
            guard index < $0.gradientCount else { return }
            $0.gradientColours[index] = colour.clampedComponents(to: Material.colourRange)
        }
    }

    /// Reorder, duplicate and remove for one stop: its pin's right-click menu and its editor's
    /// buttons. Each waits for a half-typed number (`FileMenu.afterEditing`) and is one undo step.
    private func stopActions(index: Int, count: Int) -> ColourSwatch.StopActions {
        let title = "Gradient Color \(index + 1)"
        // The stop is found again once the typed number has landed: a typed Position may have
        // moved the edited stop past this one, or be this one's own (`index(_:afterEditedStopMovedFrom:to:)`).
        func edit(_ actionName: String, _ change: @escaping (inout Material, Int) -> Void) -> () -> Void {
            {
                let editedAtClick = editingStopIndex
                FileMenu.afterEditing {
                    let now = Self.index(index, afterEditedStopMovedFrom: editedAtClick, to: editingStopIndex)
                    state.change(\.material, actionName: actionName) { change(&$0, now) }
                }
            }
        }
        return ColourSwatch.StopActions(
            canMoveLeft: index > 0,
            canMoveRight: index + 1 < count,
            canDuplicate: count < Material.gradientCountRange.upperBound,
            canRemove: count > Material.gradientCountRange.lowerBound,
            moveLeft: edit("Move Gradient Color Left") { _ = $0.moveGradientStop(from: $1, by: -1) },
            moveRight: edit("Move Gradient Color Right") { _ = $0.moveGradientStop(from: $1, by: 1) },
            duplicate: edit("Duplicate \(title)") { _ = $0.duplicateGradientStop(at: $1) },
            remove: edit("Remove \(title)") { _ = $0.removeGradientStop(at: $1) }
        )
    }

    // MARK: Drag lifecycle

    private func handleDragMove(prepare: @escaping () -> Void, apply: @escaping () -> Void) {
        drag.pendingApply = apply
        // Opens the undo step and applies the latest movement (or a tear-off that ended the wait).
        let open = {
            state.pause()
            prepare()
            state.beginEditDrag()
            drag.pendingApply?()
        }
        switch drag.edit.moved(isTyping: FileMenu.isTyping, drops: DroppedEditDrags.count) {
        case .open:
            open()
        case .waitForTyping:
            FileMenu.afterEditing {
                let after = drag.edit.typingLanded(drops: DroppedEditDrags.count)
                guard after != .calledOff else { return }
                open()
                // Released during the wait: the step just opened is closed again.
                guard after == .openThenEnd else { return }
                drag.pendingApply = nil
                activeGuideU = nil
                pendingTearOffIndex = nil
                if drag.edit.viewWentAway() {
                    state.endEditDrag(actionName: drag.actionName)
                }
            }
        case .underway:
            if !drag.edit.isWaitingForTyping {
                apply()
            }
        case .dropped:
            // An undo with the button still down dropped this drag: the rest of it moves
            // nothing, and shows no guide or tear-off for a move that won't happen.
            activeGuideU = nil
            pendingTearOffIndex = nil
        }
    }

    /// Deferred check when `@GestureState` resets: lets `onEnded` run first when a drag finishes
    /// normally, and closes the undo step cleanly via `gestureEnded()` (keeping any in-flight
    /// wait for a typed number intact) if the system cancelled the gesture without calling `onEnded`.
    private func scheduleGestureCancellationCheck() {
        let serial = drag.serial
        DispatchQueue.main.async {
            guard drag.serial == serial, drag.active else { return }
            pointerLetGo()  // as `onEnded` would have
            if drag.edit.gestureEnded() {
                state.endEditDrag(actionName: drag.actionName)
            }
        }
    }

    /// A pin's drag is over, ended or cancelled: nothing is moving or about to be torn off,
    /// and the stop lit on the fractal is the hovered one again.
    private func pointerLetGo() {
        drag.active = false
        drag.hasMoved = false
        drag.pendingTearOff = false
        pendingTearOffIndex = nil
        activeGuideU = nil
        state.viewport.highlightedStop = hoveredStopIndex
    }

    private func finishDisappearedDrag() {
        guard drag.active || drag.edit.isOpen || drag.edit.isWaitingForTyping else { return }
        drag.active = false
        drag.hasMoved = false
        drag.pendingTearOff = false
        drag.pendingApply = nil
        pendingTearOffIndex = nil
        activeGuideU = nil
        if drag.edit.viewWentAway() {
            state.endEditDrag(actionName: drag.actionName)
        }
    }
}

/// Small upward-pointing triangle atop a gradient stop pin.
private nonisolated struct PinTip: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
