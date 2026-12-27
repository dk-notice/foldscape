import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The Color tab's three setting sections (step 70-1): Palette (full-width Oklab gradient preview
/// with Photo Palette Drop, swatches + count stepper, Reverse and Tune…), Color Mapping (Source,
/// Wrap/Clamp, Repeat + Offset or Min + Max as number tiles), and Upward Tint (collapsible
/// Slope amount, Top color and Slope angle). The inline Palette Library lives in
/// `Inspector+PaletteLibrary.swift`. Every change goes through `AppState.set` / `change`, so it
/// can be undone, and every row fits `265 pt` (280 pt minimum width with always-on scroll bars).
extension Inspector {
    // MARK: Palette

    var paletteSection: some View {
        let material = state.scene.material.clamped()
        return InspectorSection(
            title: "Palette",
            isExpanded: $showsColour,
            reset: {
                state.change(\.material, actionName: "Reset Palette") { $0 = $0.withDefaultPalette() }
            },
            status: InspectorStatus.palette(material),
            marks: ["material.gradientColours", "material.gradientEmissions", "material.gradientCount"]
        ) {
            VStack(alignment: .leading, spacing: 6) {
                GradientStrip(material: material, height: 18)
                    .overlay {
                        if isDroppingPhoto {
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(Color.accentColor, lineWidth: 2)
                                .background(RoundedRectangle(cornerRadius: 4).fill(Color.accentColor.opacity(0.25)))
                        }
                    }
                    .onDrop(of: [.fileURL, .image], isTargeted: $isDroppingPhoto) { providers in
                        handlePhotoDrop(providers)
                    }
                    .help("A preview of the gradient. Drop any image file onto this bar to extract a 3D-safe Oklab palette.")

                HStack(spacing: 4) {
                    ForEach(0..<material.gradientCount, id: \.self) { index in
                        gradientSwatch(index, colour: material.gradientColours[index], count: material.gradientCount)
                    }
                    Spacer(minLength: 4)
                    Text("\(material.gradientCount)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    ControlStepper("Number of gradient colors", value: gradientCount, in: Material.gradientCountRange) {
                        Text("Number of gradient colors")
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .help("How many colors are used in the gradient (2 to 5). Lowering keeps hidden colors if you raise it again.")
                }
                .help("The gradient's colors, in order. Click a swatch to edit, set its glow, reorder, or remove it (or right-click); the stepper adds or removes colors at the end.")
            }
            .marked("material.gradientColours", "material.gradientEmissions", "material.gradientCount")

            if !state.filtersInspector {
                HStack(spacing: 6) {
                    ControlButton("Reverse", systemImage: "arrow.left.arrow.right") {
                        FileMenu.afterEditing { reverseGradient() }
                    }
                    .help("Reverse the gradient stops, keeping each stop's emission paired.")

                    ControlButton("Tune…", value: showsGradientTune ? "open" : nil, action: {
                        FileMenu.afterEditing { showsGradientTune.toggle() }
                    }) {
                        Label("Tune…", systemImage: "slider.horizontal.3")
                    }
                    .popover(isPresented: $showsGradientTune, arrowEdge: .leading) {
                        GradientTunePopover(state: state)
                            .environment(\.controlRegister, state.controlRegister)
                            .environment(\.controlSection, "Tune Gradient")
                            .environment(\.controlIsInRows, false)
                            .environment(\.controlIsInPopover, true)
                    }
                    .onChange(of: showsGradientTune) { _, open in
                        if !open { state.controlRegister?.removeSection("Tune Gradient") }
                    }
                    .help("Nudge Hue, Saturation, and Lightness across all active gradient colors in Oklab.")

                    Spacer(minLength: 0)
                }
                .controlSize(.small)
            }
        }
    }

    // MARK: Color Mapping

    var colorMappingSection: some View {
        let material = state.scene.material.clamped()
        let mixed = material.gradientSourceMorph != nil
        let sourceTitle = mixed ? "Mixed" : material.gradientSource.name
        return InspectorSection(
            title: "Color Mapping",
            isExpanded: $showsColorMapping,
            reset: {
                state.change(\.material, actionName: "Reset Color Mapping") { $0 = $0.withDefaultColorMapping() }
            },
            status: InspectorStatus.colorMapping(material),
            marks: ["material.gradientSource", "material.gradientSourceMorph",
                    "material.gradientClamp", "material.gradientMin", "material.gradientMax",
                    "material.gradientRepeat", "material.gradientOffset"]
        ) {
            ScrubFieldRow(marks: ["material.gradientSource", "material.gradientSourceMorph", "material.gradientClamp"]) {
                menuTile(
                    "Source",
                    title: sourceTitle,
                    current: sourceTitle,
                    help: "What part of the shape drives the gradient: Orbit, Cavity, Creases, Curvature (crevices to worn edges), Fresnel Rim, Strata, Radial, or 3D Veining.",
                    items: Material.GradientSource.allCases.map { source in
                        .option(ControlOption(title: source.name) {
                            FileMenu.afterEditing {
                                state.change(\.material, actionName: "Change Gradient Source") {
                                    $0.gradientSource = source
                                    $0.gradientSourceMorph = nil
                                }
                            }
                        })
                    }
                )
                .marked("material.gradientSource", "material.gradientSourceMorph")

                controlTile(
                    "Range",
                    help: "Wrap loops the gradient seamlessly with Repeat and Offset. Clamp pins the first color at Min and the last at Max so outer faces stay solid without wrapping."
                ) {
                    ControlPicker("Gradient range", selection: Binding<Bool>(
                        get: { state.scene.material.gradientClamp },
                        set: { newValue in
                            FileMenu.afterEditing {
                                state.set(\.material.gradientClamp, to: newValue,
                                          actionName: newValue ? "Clamp Gradient" : "Wrap Gradient")
                            }
                        }), ["Wrap": false, "Clamp": true])
                        .pickerStyle(.segmented)
                        .padding(.vertical, -2)
                }
                .marked("material.gradientClamp")
            }

            if !material.gradientClamp || state.filtersInspector {
                ScrubFieldRow(marks: ["material.gradientRepeat", "material.gradientOffset"]) {
                    scrubField("Repeat", \.material.gradientRepeat, range: Material.gradientRepeatRange,
                               bar: .gradientRepeat,
                               help: "How often the colors repeat. Higher: narrower, busier bands.")
                        .marked("material.gradientRepeat")
                    scrubField("Offset", \.material.gradientOffset, range: Material.gradientOffsetRange,
                               bar: SliderTravel(range: Material.gradientOffsetRange),
                               help: "Slides the colors along the bands; 1 is a whole loop. Changed between timeline keys, it makes the colors flow over the shape.")
                        .marked("material.gradientOffset")
                }
            }
            if material.gradientClamp || state.filtersInspector {
                ScrubFieldRow(marks: ["material.gradientMin", "material.gradientMax"]) {
                    scrubField("Min", \.material.gradientMin, range: Material.gradientBoundRange,
                               bar: .gradientBound,
                               help: "Driver value where the first gradient color starts; values below it hold the first color solid.")
                        .marked("material.gradientMin")
                    scrubField("Max", \.material.gradientMax, range: Material.gradientBoundRange,
                               bar: .gradientBound,
                               help: "Driver value where the last gradient color ends; values above it hold the last color solid. Set below Min to invert.")
                        .marked("material.gradientMax")
                }
            }
        }
    }

    // MARK: Upward Tint

    var upwardTintSection: some View {
        let material = state.scene.material.clamped()
        return InspectorSection(
            title: "Upward Tint",
            isExpanded: $showsUpwardTint,
            reset: {
                state.change(\.material, actionName: "Reset Upward Tint") { $0 = $0.withDefaultUpwardTint() }
            },
            status: InspectorStatus.upwardTint(material),
            marks: ["material.top", "material.slopeAmount", "material.slopeAngle"]
        ) {
            ScrubFieldRow(marks: ["material.slopeAmount"]) {
                scrubField("Slope amount", \.material.slopeAmount, range: Material.amountRange, bar: .slopeAmount,
                           help: "How much of the top color covers surfaces that face up, like snow on ledges. 0: none.")
                    .marked("material.slopeAmount")
            }
            if material.slopeAmount > 0 || state.filtersInspector {
                ScrubFieldRow(marks: ["material.top", "material.slopeAngle"]) {
                    controlTile("Top color", help: Self.topColourHelp) {
                        colourSwatch("Top Color", \.material.top, range: Material.colourRange, help: Self.topColourHelp)
                    }
                    .marked("material.top")
                    scrubField("Slope angle", \.material.slopeAngle, range: Material.slopeAngleRange,
                               bar: .slopeAngle, unit: "°",
                               help: "How far from level a surface may tilt and still get the top color. Higher: it creeps further down the sides.")
                        .marked("material.slopeAngle")
                }
            }
        }
    }

    // MARK: Palette actions (shared with Inspector+PaletteLibrary.swift)

    /// Writes a curated 3D palette's colours, emissions, and optional metallic veins as one undo step.
    func applyGradientSet(_ set: GradientSet) {
        state.change(\.material, actionName: "\(set.name) Gradient") { $0.applyGradientSet(set) }
    }

    func applyHarmonizedGradient() {
        applyPlainGradient(Material.harmonizedGradient(), actionName: "Harmonize Gradient")
    }

    /// Replaces the gradient's colours and clears any active stop emissions or palette metallic drivers.
    private func applyPlainGradient(_ colours: [SIMD3<Double>], actionName: String) {
        state.change(\.material, actionName: actionName) {
            $0 = $0.clamped()
            $0.applyGradient(colours)
            $0.gradientEmissions = Array(repeating: 0, count: Material.gradientColourCount)
            $0.roughnessDriver = .defaultRoughness
            $0.metalDriver = .defaultMetal
        }
    }

    private func reverseGradient() {
        state.change(\.material, actionName: "Reverse Gradient") { $0.reverseGradient() }
    }

    func pickPhotoForPalette() {
        let panel = NSOpenPanel()
        panel.title = "Choose Image for Palette"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        extractAndApplyPhotoPalette(from: url)
    }

    private func extractAndApplyPhotoPalette(from url: URL) {
        guard url.isFileURL else {
            state.viewport.showNotice("Could not read image for palette", duration: .seconds(2.2))
            return
        }
        Task.detached(priority: .userInitiated) {
            let colours = PhotoPaletteExtractor.extract(from: url)
            await MainActor.run {
                applyPhotoColours(colours)
            }
        }
    }

    @MainActor
    private func applyPhotoColours(_ colours: [SIMD3<Double>]?) {
        guard let colours else {
            state.viewport.showNotice("Could not read image for palette", duration: .seconds(2.2))
            return
        }
        FileMenu.afterEditing { applyPlainGradient(colours, actionName: "Palette from Photo") }
    }

    private func handlePhotoDrop(_ providers: [NSItemProvider]) -> Bool {
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else {
                    url = item as? URL
                }
                let colours = url.flatMap { PhotoPaletteExtractor.extract(from: $0) }
                Task { @MainActor in
                    applyPhotoColours(colours)
                }
            }
            return true
        }
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) {
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                let colours = data.flatMap { PhotoPaletteExtractor.extract(from: $0) }
                Task { @MainActor in
                    applyPhotoColours(colours)
                }
            }
            return true
        }
        return false
    }

    private var gradientCount: Binding<Int> {
        Binding(get: { state.scene.material.clamped().gradientCount },
                set: { newValue in
                    FileMenu.afterEditing {
                        state.change(\.material, actionName: "Change Number of Gradient Colors") {
                            $0 = $0.clamped()
                            $0.gradientCount = newValue.clamped(to: Material.gradientCountRange)
                        }
                    }
                })
    }

    /// Gradient colour `index`'s swatch, showing `colour` (from the clamped material, whose list
    /// is always full length), with reorder and remove controls.
    private func gradientSwatch(_ index: Int, colour: SIMD3<Double>, count: Int) -> some View {
        let title = "Gradient Color \(index + 1)"
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: colour,
            set: { newValue in
                state.change(\.material, actionName: actionName) {
                    $0 = $0.clamped()  // the list full length
                    $0.gradientColours[index] = newValue.clampedComponents(to: Material.colourRange)
                }
            },
            onDrag: drag(actionName),
            emission: gradientEmissionEditing(index, title: title),
            stopActions: ColourSwatch.StopActions(
                canMoveLeft: index > 0,
                canMoveRight: index + 1 < count,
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
                remove: {
                    FileMenu.afterEditing {
                        state.change(\.material, actionName: "Remove \(title)") {
                            _ = $0.removeGradientStop(at: index)
                        }
                    }
                }
            ))
    }

    static let emissionHelp = "Light this color gives off on its own, illuminating nearby surfaces. 0: none. Higher: a brighter glow."

    static let topColourHelp = "A color laid on surfaces that face up, like snow on ledges. Slope amount and Slope angle say how much."

    private func gradientEmissionEditing(_ index: Int, title: String) -> ColourSwatch.EmissionEditing {
        let actionName = "Change \(title) Emission"
        return ColourSwatch.EmissionEditing(
            value: state.scene.material.clamped().gradientEmissions[index],
            set: { newValue in
                state.change(\.material, actionName: actionName) {
                    $0 = $0.clamped()
                    $0.gradientEmissions[index] = newValue.clamped(to: Material.emissionRange)
                }
            },
            onDrag: drag(actionName))
    }
}
