import SwiftUI

/// The docked, drag-resizable panel on the right of the window, in eight tabs (`InspectorTab`):
/// every fractal, look and camera value, editable. This file is the panel itself: its width, which
/// sections are open, and which sections each tab shows. The tabs are in `InspectorTabBar.swift`,
/// the row functions every section uses in `InspectorRows.swift`, and each section in its own
/// `Inspector+Name.swift`. The mixer is in the strip under the picture (`MixerStrip`).
struct Inspector: View {
    let state: AppState

    static let defaultWidth: CGFloat = 310
    static let compactMaxWidth: CGFloat = 340
    static let widthRange: ClosedRange<CGFloat> = 280...420

    /// Live drag state kept out of `@Observable` `AppState` so resizing never triggers window-wide
    /// invalidations per pixel. Using `@GestureState` guarantees cancelled drags reset cleanly.
    @GestureState private var dragTranslationWidth: CGFloat?
    @State private var dragStartWidth: CGFloat?

    /// Effective Inspector width for a remembered user width and compact-window state.
    static func effectiveWidth(userWidth: CGFloat, isCompactWindow: Bool) -> CGFloat {
        let base = userWidth.clamped(to: widthRange)
        return isCompactWindow ? min(base, compactMaxWidth) : base
    }

    /// Leading-edge drag: pulling left (`translation < 0`) widens the right-hand Inspector.
    static func draggedWidth(from start: CGFloat, translation: CGFloat,
                             isCompactWindow: Bool = false) -> CGFloat {
        let upper = isCompactWindow ? compactMaxWidth : widthRange.upperBound
        return (start - translation).clamped(to: widthRange.lowerBound...upper)
    }

    private var shownWidth: CGFloat {
        let settled = settledWidth
        guard let delta = dragTranslationWidth else { return settled }
        return Self.draggedWidth(from: dragStartWidth ?? settled, translation: delta,
                                 isCompactWindow: state.workspace.isCompactWindow)
    }

    // Which sections are open: a viewing choice, remembered across launches, not in scene files.
    // The busy or optional ones (placement, cutout, 4D slice, folds, fold transforms, detail
    // iterations, fog, ground) start closed; optional sections auto-expand when switched on.
    @AppStorage("section.placement") var showsPlacement = false
    @AppStorage("section.fractal") var showsFractal = true
    @AppStorage("section.baseShape") var showsBaseShape = true
    @AppStorage("section.cutout") var showsCutout = false
    @AppStorage("section.slice4D") var showsSlice4D = false
    @AppStorage("section.foldPlanes") var showsFolds = false  // the key from before step 69b-1 merged Box & Sphere in
    @AppStorage("section.foldPlaneList") var showsFoldPlaneList = false
    @AppStorage("section.schedule") var showsSchedule = false
    @AppStorage("section.spaceWarp") var showsSpaceWarp = false
    @AppStorage("section.foldTransforms") var showsFoldTransforms = false
    @AppStorage("section.material") var showsColour = true  // the key from before step 34a split it
    @AppStorage("section.paletteLibrary") var showsPaletteLibrary = true
    @AppStorage("section.colorMapping") var showsColorMapping = true
    @AppStorage("section.upwardTint") var showsUpwardTint = false
    // Surface (step 70-2a): choosing a material and refining its finish start open.
    @AppStorage("section.surfaceMaterial") var showsSurfaceMaterial = true
    @AppStorage("section.finish") var showsFinish = true
    @AppStorage("section.texture") var showsTexture = false
    @AppStorage("section.lightThrough") var showsLightThrough = false
    @AppStorage("section.materialMask") var showsMaterialMask = false
    @AppStorage("section.ownPatterns") var showsOwnPatterns = false
    @AppStorage("section.emission") var showsEmission = false
    @AppStorage("section.cutFace") var showsCutFace = false
    @AppStorage("section.lighting") var showsLighting = true
    @AppStorage("section.mood") var showsMood = true
    @AppStorage("section.sky") var showsSky = true
    @AppStorage("section.backdrop") var showsBackdrop = false
    @AppStorage("section.globalLight") var showsGlobalLight = true
    @AppStorage("section.fog") var showsFog = false
    @AppStorage("section.ground") var showsGround = false
    // Post's six sections (step 72-2). Tone keeps the key the one Post section had.
    @AppStorage("section.post") var showsPost = true
    @AppStorage("section.postGrade") var showsPostGrade = true
    @AppStorage("section.postCurve") var showsPostCurve = false
    @AppStorage("section.postBloom") var showsPostBloom = true
    @AppStorage("section.postOptics") var showsPostOptics = true
    @AppStorage("section.postGrain") var showsPostGrain = true
    @AppStorage("section.camera") var showsCamera = true
    @AppStorage("section.lens") var showsLens = true
    /// Which channel Grade's lift / gamma / gain tiles edit.
    @State var gradeChannel = GradeChannel.all
    /// Which channel Tone Curve's graph and tiles edit.
    @State var curveChannel = GradeChannel.all
    /// Inline gradient tune controls and photo-drop highlight in `Inspector+Colour.swift`.
    @State var showsGradientTune = false
    @State var isDroppingPhoto = false
    /// Each key's changed paths, for the marks (`SettingMark`): worked out again only for keys
    /// that changed, since the inspector redraws at drag rate.
    @State private var changeCache = KeyChangeCache()

    var body: some View {
        let marks = marks, filters = state.filtersInspector
        // The tabs something changes on, for their dots and an empty tab's line.
        let animatedTabs = InspectorTab.showing(anyOf: marks.animated)
        HStack(spacing: 0) {
            resizeHandle
                .zIndex(1)
            VStack(spacing: 0) {
                tabBar(animatedTabs: animatedTabs)
                    .environment(\.controlRegister, state.controlRegister)
                Divider()
                ScrollView {
                    // Xcode's inspector look: labels right-aligned in a left column, controls on the right.
                    VStack(alignment: .leading, spacing: 8) {
                        if filters, !animatedTabs.contains(state.workspace.inspectorTab) {
                            Text("Nothing on this tab changes in the clip.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .padding(.top, 8)
                        }
                        // A split tab's halves share a scope, so both carry its Mutate bar.
                        if !filters, let scope = state.inspectorMutationScope {
                            mutateBar(for: scope)
                        }
                        switch state.workspace.inspectorTab {
                        // Fractal's and Transform's sections are in the redesign's order
                        // (UI-012 of the inspector review; steps 69a–c laid them out), split
                        // over two tabs in step 70a.
                        case .fractal:
                            fractalSection
                            baseShapeSection
                            foldsSection
                            detailIterationsSection
                        case .transform:
                            foldTransformsSection
                            spaceWarpSection
                            slice4DSection
                            cutoutSection
                            placementSection
                        case .colour:
                            paletteSection
                            paletteLibrarySection
                            colorMappingSection
                            upwardTintSection
                        case .surface:
                            // The Surface review's order (UI-030): choose a material, then
                            // refine it. Material Mask replaced Material Drivers (step 70e-1).
                            surfaceMaterialSection
                            finishSection
                            textureSection
                            lightThroughSection
                            materialMaskSection
                            emissionSection
                            cutFaceSection
                        case .light:
                            // Step 71-1: a mood to start from, the lights, then the sky's
                            // light and what holds for all the light.
                            moodSection
                            lightsSection
                            skyLightSection
                            globalLightSection
                        // What is seen behind the shape (step 71-2 brought the backdrop
                        // here from Light), then what lies between and under.
                        // No Mutate bar: Mutate Light leaves fog and the ground alone.
                        case .world:
                            backdropSection
                            fogSection
                            groundSection
                        case .camera:
                            cameraSection
                            lensSection
                        case .post:
                            postSections
                        }
                    }
                    .labeledContentStyle(InspectorRow())
                    .environment(\.settingMarks, marks)
                    .environment(\.filtersInspector, filters)
                    .environment(\.hidesUnmarkedRows, filters)
                    .environment(\.controlRegister, state.controlRegister)
                    .environment(\.controlIsInRows, true)
                    .coordinateSpace(.named(ControlRegister.rowsSpace))
                    .environment(state)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                    // The width the scroll view offers, not the panel's: with the Mac's "Show
                    // scroll bars" set to Always the scroller takes its width from the scroll
                    // view, and rows as wide as the panel were centered in what was left, which
                    // cut the left margin and a heading's timeline dot with it. `minWidth: 0`:
                    // where a row can't shrink that far (Color at 280 points), the frame
                    // still takes the offered width and the row's right end runs under the
                    // scroller, instead of the whole content growing and being centered again.
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                }
                .frame(width: shownWidth)
                if state.timeline.animatesAnything {
                    Divider()
                    onlyAnimatedFooter
                        .environment(\.controlRegister, state.controlRegister)
                }
            }
            .frame(width: shownWidth)
            .clipped()
            .background(.bar)
        }
        .onChange(of: dragTranslationWidth == nil) { _, ended in
            if ended { dragStartWidth = nil }
        }
        .onDisappear { dragStartWidth = nil }
    }

    private var settledWidth: CGFloat {
        Self.effectiveWidth(userWidth: state.workspace.inspectorWidth, isCompactWindow: state.workspace.isCompactWindow)
    }

    private var resizeHandle: some View {
        PanelResizeHandle(
            translation: $dragTranslationWidth,
            help: "Drag to resize the Inspector. Double-click to reset width.",
            onBegan: { if dragStartWidth == nil { dragStartWidth = settledWidth } },
            onEnded: { translation in
                state.workspace.inspectorWidth = Self.draggedWidth(
                    from: dragStartWidth ?? settledWidth,
                    translation: translation,
                    isCompactWindow: state.workspace.isCompactWindow
                )
                dragStartWidth = nil
            },
            onReset: { state.workspace.inspectorWidth = Self.defaultWidth }
        )
    }

    /// What the rows mark (step 38c): what the selected key changes (none while playing), and
    /// what changes anywhere in the clip.
    private var marks: SettingMarks {
        if state.isEditingDrag, let frozen = changeCache.frozenMarks { return frozen }
        let timeline = state.timeline
        var marks = SettingMarks(animated: timeline.animatedPaths(paths: { [changeCache] track, before, key in
            changeCache.changedPaths(track, before: before, key: key)
        }))
        if !state.isPlaying, let key = state.keyAtCursor {
            marks.changed = timeline.changedPaths(at: key.time, in: state.selectedKeyRow.tracks,
                                                  paths: { [changeCache] track, before, key in
                changeCache.changedPaths(track, before: before, key: key)
            })
        }
        changeCache.frozenMarks = marks
        return marks
    }

    /// Compact per-tab Mutate bar (Shape, Surface or one of its halves, or Light) with Gentle / Medium / Wild strength
    /// and a quick link to the 3×3 Variations grid. On Color and Surface a menu narrows Surface to
    /// its colors or its finish (step 70c), and the button is the dice alone beside it: the menu
    /// names what it mutates, and button, two menus and the grid button don't fit the panel with
    /// a title as well (measured: about 320 points, the panel's default being 310). Every scene
    /// edit runs through `afterEditing`.
    private func mutateBar(for scope: Mutation.Scope) -> some View {
        HStack(spacing: 6) {
            ControlButton("Mutate \(scope.name)", action: { FileMenu.afterEditing { state.mutate(scope) } }) {
                if scope.isSurface {
                    Label("Mutate \(scope.name)", systemImage: "dice").labelStyle(.iconOnly)
                } else {
                    Label("Mutate \(scope.name)", systemImage: "dice")
                }
            }
            .help(Self.mutateHelp(scope))
            if scope.isSurface {
                ControlPicker("Mutate what", selection: Bindable(state.studio).surfaceMutationScope,
                              Mutation.Scope.surfaceScopes, title: \.name)
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
                .help("What Mutate and Variations change here. Surface: colors and finish together. Colors: the palette and where it lands, keeping the finish. Finish: reflections, texture, light through and glow, keeping the colors.")
            }
            ControlPicker("Strength", selection: Bindable(state.studio).mutationStrength,
                          Mutation.Strength.allCases, title: \.name)
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .help("How far Mutate moves \(scope.name.lowercased()) settings: Gentle, Medium, or Wild.")
            Spacer(minLength: 0)
            ControlButton("Variations", systemImage: "square.grid.3x3") { FileMenu.afterEditing { state.openVariations(scope: scope) } }
                .labelStyle(.iconOnly)
                .help("Open 8 visual \(scope.name.lowercased()) variations in the Studio Drawer (⌥⌘V).")
        }
        .controlSize(.small)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.08), lineWidth: 1))
        .padding(.top, 8)
    }

    private static func mutateHelp(_ scope: Mutation.Scope) -> String {
        switch scope {
        case .colours: "Mutate Colors: vary the palette and where its colors land at the chosen strength, keeping the finish (one undo step)."
        case .finish: "Mutate Finish: vary the finish at the chosen strength (reflections, texture, light through and glow), keeping the palette and where its colors land (one undo step)."
        case .surface: "Mutate Surface: vary colors and finish together at the chosen strength while keeping the rest of the scene intact (one undo step)."
        case .shape, .light: "Vary \(scope.name.lowercased()) settings at the chosen strength while keeping the rest of the scene intact (one undo step)."
        }
    }
}
