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
///
/// Every drag runs in a fixed named coordinate space on the outer container (never a moving handle's
/// own frame), places handles with `.offset` rather than `.position` (keeping accessibility frames
/// compact), and brackets each drag in one undo step with a cancellation guard.
struct GradientRampEditor: View {
    let state: AppState
    @Binding var isDroppingPhoto: Bool
    let onPhotoDrop: ([NSItemProvider]) -> Bool
    let onDrag: (String) -> (Bool) -> Void

    /// Horizontal inset on both ends so pins at 0% and 100% stay inside the panel without clipping.
    private static let barInset: CGFloat = 8
    private static let diamondTrackHeight: CGFloat = 13
    private static let barHeight: CGFloat = 26
    private static let pinTrackHeight: CGFloat = 22
    private static let totalHeight: CGFloat = diamondTrackHeight + barHeight + pinTrackHeight
    private static let clickSlop: CGFloat = 3
    private static let tearOffDistance: CGFloat = 26
    private static let trackSpace = "gradientRampTrack"
    private static let barSlices = 128

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlRegister) private var controlRegister
    @State private var editingStopIndex: Int?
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
        var hasMoved = false
        var startLocation = CGPoint.zero
        var currentStopIndex = 0
        var startPosition = 0.0
        var currentMidpointIndex = 0
        var startMidpoint = 0.5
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

    var body: some View {
        let material = state.scene.material.clamped()
        let count = material.gradientCount
        let diamonds = Self.midpointHandles(for: material)

        GeometryReader { geo in
            let barWidth = max(geo.size.width - Self.barInset * 2, 1)

            ZStack(alignment: .topLeading) {
                // 1. Midpoint diamond track (top)
                ForEach(diamonds) { handle in
                    midpointDiamond(handle, barWidth: barWidth)
                        .offset(x: Self.barInset + CGFloat(handle.u) * barWidth - 7, y: 0)
                }

                // 2. Gradient preview bar (middle) — click to add a stop, drop photo to extract palette
                gradientBar(material: material, count: count, width: barWidth)
                    .offset(x: Self.barInset, y: Self.diamondTrackHeight)

                // 3. Draggable stop pins (bottom)
                ForEach(0..<count, id: \.self) { index in
                    stopPin(index: index, material: material, count: count, barWidth: barWidth)
                        .offset(x: Self.barInset + CGFloat(material.gradientPositions[index]) * barWidth - 9,
                                y: Self.diamondTrackHeight + Self.barHeight - 2)
                }
            }
            .coordinateSpace(name: Self.trackSpace)
        }
        .frame(height: Self.totalHeight)
        .onChange(of: count) { _, newCount in
            if let editing = editingStopIndex, editing >= newCount {
                editingStopIndex = nil
            }
        }
        .onChange(of: pinGestureLive) { _, live in
            if !live { finishCancelledDrag(actionName: "Move Gradient Color") }
        }
        .onChange(of: midpointGestureLive) { _, live in
            if !live { finishCancelledDrag(actionName: "Adjust Gradient Midpoint") }
        }
        .onDisappear {
            finishCancelledDrag(actionName: "Edit Gradient")
        }
    }

    // MARK: Gradient bar

    private func gradientBar(material: Material, count: Int, width: CGFloat) -> some View {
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
                            drag.hasMoved = true
                            drag.actionName = "Adjust Gradient Midpoint"
                            drag.startLocation = value.startLocation
                            drag.currentMidpointIndex = handle.segmentIndex
                            drag.startMidpoint = handle.midpoint
                            drag.segmentSpan = max(handle.span, 0.02)
                        }
                        let dx = Double(value.location.x - drag.startLocation.x)
                        let fine = NSEvent.modifierFlags.contains(.option) ? 0.1 : 1.0
                        let deltaU = (dx / Double(barWidth)) * fine
                        let apply: () -> Void = {
                            let nextMid = (drag.startMidpoint + deltaU / drag.segmentSpan)
                                .clamped(to: Material.gradientMidpointRange)
                            state.change(\.material, actionName: "Adjust Gradient Midpoint") {
                                $0.setGradientMidpoint(at: drag.currentMidpointIndex, to: nextMid)
                            }
                            let m = state.scene.material.clamped()
                            let pStart = m.gradientPositions[drag.currentMidpointIndex]
                            let raw = pStart + drag.segmentSpan * nextMid
                            activeGuideU = raw >= 1.0 ? raw - 1.0 : raw
                        }
                        handleDragMove(prepare: {
                            drag.startMidpoint = state.scene.material.clamped().gradientMidpoints[drag.currentMidpointIndex]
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

        let isPopoverPresented = Binding<Bool>(
            get: { editingStopIndex == index },
            set: { open in
                if open {
                    editingStopIndex = index
                } else if editingStopIndex == index {
                    editingStopIndex = nil
                }
            }
        )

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
        .frame(width: 18, height: Self.pinTrackHeight, alignment: .top)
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
                        drag.hasMoved = false
                        drag.startLocation = value.startLocation
                        drag.currentStopIndex = index
                        drag.startPosition = position
                        drag.pendingTearOff = false
                    }
                    let dx = value.location.x - drag.startLocation.x
                    let dy = value.location.y - drag.startLocation.y
                    if !drag.hasMoved {
                        guard hypot(dx, dy) >= Self.clickSlop else { return }
                        drag.hasMoved = true
                        drag.actionName = "Move Gradient Color"
                    }
                    let fine = NSEvent.modifierFlags.contains(.option) ? 0.1 : 1.0
                    let apply: () -> Void = {
                        let canRemove = state.scene.material.clamped().gradientCount > Material.gradientCountRange.lowerBound
                        let wantsTearOff = canRemove && dy > Self.tearOffDistance
                        drag.pendingTearOff = wantsTearOff
                        if pendingTearOffIndex != (wantsTearOff ? drag.currentStopIndex : nil) {
                            pendingTearOffIndex = wantsTearOff ? drag.currentStopIndex : nil
                        }
                        if !wantsTearOff {
                            let nextPos = (drag.startPosition + (Double(dx) / Double(barWidth)) * fine)
                                .clamped(to: Material.gradientPositionRange)
                            var updatedIndex = drag.currentStopIndex
                            state.change(\.material, actionName: "Move Gradient Color") {
                                updatedIndex = $0.moveGradientStopPosition(from: drag.currentStopIndex, to: nextPos)
                            }
                            drag.currentStopIndex = updatedIndex
                            activeGuideU = nextPos
                        } else {
                            activeGuideU = nil
                        }
                    }
                    handleDragMove(prepare: {
                        drag.startPosition = state.scene.material.clamped().gradientPositions[drag.currentStopIndex]
                    }, apply: apply)
                }
                .onEnded { _ in
                    let wasClick = !drag.hasMoved
                    let tearOff = drag.pendingTearOff
                    let finalIndex = drag.currentStopIndex
                    drag.active = false
                    drag.hasMoved = false
                    drag.pendingTearOff = false
                    pendingTearOffIndex = nil
                    activeGuideU = nil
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
        .popover(isPresented: isPopoverPresented, arrowEdge: .leading) {
            ColourEditorPopover(
                label: title,
                colour: colour,
                set: { newValue in
                    state.change(\.material, actionName: actionName) {
                        $0 = $0.clamped()
                        guard index < $0.gradientCount else { return }
                        $0.gradientColours[index] = newValue.clampedComponents(to: Material.colourRange)
                    }
                },
                onDrag: onDrag(actionName),
                position: ColourSwatch.PositionEditing(
                    value: position,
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
                    value: emission,
                    set: { newValue in
                        state.change(\.material, actionName: "Change \(title) Emission") {
                            $0 = $0.clamped()
                            guard index < $0.gradientCount else { return }
                            $0.gradientEmissions[index] = newValue.clamped(to: Material.emissionRange)
                        }
                    },
                    onDrag: onDrag("Change \(title) Emission")
                ),
                stopActions: ColourSwatch.StopActions(
                    canMoveLeft: index > 0,
                    canMoveRight: index + 1 < count,
                    canDuplicate: count < Material.gradientCountRange.upperBound,
                    canRemove: count > Material.gradientCountRange.lowerBound,
                    moveLeft: {
                        FileMenu.afterEditing {
                            state.change(\.material, actionName: "Move Gradient Color Left") {
                                _ = $0.moveGradientStop(from: index, by: -1)
                            }
                        }
                    },
                    moveRight: {
                        FileMenu.afterEditing {
                            state.change(\.material, actionName: "Move Gradient Color Right") {
                                _ = $0.moveGradientStop(from: index, by: 1)
                            }
                        }
                    },
                    duplicate: {
                        FileMenu.afterEditing {
                            state.change(\.material, actionName: "Duplicate \(title)") {
                                _ = $0.duplicateGradientStop(at: index)
                            }
                        }
                    },
                    remove: {
                        FileMenu.afterEditing {
                            state.change(\.material, actionName: "Remove \(title)") {
                                _ = $0.removeGradientStop(at: index)
                            }
                        }
                    }
                ),
                close: { editingStopIndex = nil }
            )
            .preferredColorScheme(colorScheme)
            .environment(\.controlRegister, controlRegister)
            .environment(\.controlSection, title)
            .environment(\.controlIsInRows, false)
            .environment(\.controlIsInPopover, true)
        }
        .onChange(of: isEditing) { _, open in
            if !open { controlRegister?.removeSection(title) }
        }
        .contextMenu {
            Button("Edit Color…") {
                FileMenu.afterEditing { editingStopIndex = index }
            }
            Divider()
            Button("Move Left") {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Move Gradient Color Left") {
                        _ = $0.moveGradientStop(from: index, by: -1)
                    }
                }
            }
            .disabled(index == 0)
            Button("Move Right") {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Move Gradient Color Right") {
                        _ = $0.moveGradientStop(from: index, by: 1)
                    }
                }
            }
            .disabled(index + 1 >= count)
            Button("Duplicate Stop") {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Duplicate \(title)") {
                        _ = $0.duplicateGradientStop(at: index)
                    }
                }
            }
            .disabled(count >= Material.gradientCountRange.upperBound)
            Divider()
            Button("Remove Stop", role: .destructive) {
                FileMenu.afterEditing {
                    state.change(\.material, actionName: "Remove \(title)") {
                        _ = $0.removeGradientStop(at: index)
                    }
                }
            }
            .disabled(count <= Material.gradientCountRange.lowerBound)
        }
        .control(title, .colour(value: colour, set: { [state, onDrag] newValue in
            FileMenu.afterEditing {
                let drag = onDrag(actionName)
                drag(true)
                state.change(\.material, actionName: actionName) {
                    $0 = $0.clamped()
                    guard index < $0.gradientCount else { return }
                    $0.gradientColours[index] = newValue.clampedComponents(to: Material.colourRange)
                }
                drag(false)
            }
        }, openEditor: {
            editingStopIndex = (editingStopIndex == index ? nil : index)
        }))
        .help("\(title) at \(percent)%. Drag sideways to move (Option: fine), drag down off the bar to remove, or click to edit color, position, and glow.")
        .accessibilityLabel(title)
    }

    private func handleDragMove(prepare: @escaping () -> Void, apply: @escaping () -> Void) {
        drag.pendingApply = apply
        switch drag.edit.moved(isTyping: FileMenu.isTyping) {
        case .open:
            state.pause()
            prepare()
            state.beginEditDrag()
            apply()
        case .waitForTyping:
            FileMenu.afterEditing {
                switch drag.edit.typingLanded() {
                case .calledOff:
                    break
                case .open:
                    state.pause()
                    prepare()
                    state.beginEditDrag()
                    drag.pendingApply?()
                case .openThenEnd:
                    state.pause()
                    prepare()
                    state.beginEditDrag()
                    drag.pendingApply?()
                    if drag.edit.viewWentAway() {
                        state.endEditDrag(actionName: drag.actionName)
                    }
                }
            }
        case .underway:
            if !drag.edit.isWaitingForTyping {
                apply()
            }
        }
    }

    private func finishCancelledDrag(actionName: String) {
        guard drag.active || drag.edit.isOpen || drag.edit.isWaitingForTyping else { return }
        drag.active = false
        drag.hasMoved = false
        drag.pendingTearOff = false
        drag.pendingApply = nil
        pendingTearOffIndex = nil
        activeGuideU = nil
        if drag.edit.viewWentAway() {
            state.endEditDrag(actionName: actionName)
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
