import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The Color tab's three setting sections (steps 70-1, 70b-1): Palette (direct-manipulation
/// 2–8 stop gradient ramp with movable pins, midpoint diamonds, Smooth/Linear/Step curve, Photo
/// Palette Drop, Reverse, and inline Oklab Tune), Color Mapping (Source, Wrap/Clamp, Repeat +
/// Offset or Min + Max as number tiles), and Upward Tint (collapsible Slope amount, Top color and
/// Slope angle). The inline Palette Library lives in `Inspector+PaletteLibrary.swift`. Every change
/// goes through `AppState.set` / `change`, so it can be undone, and every row fits `265 pt`
/// (280 pt minimum width with always-on scroll bars).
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
            marks: ["material.gradientColours", "material.gradientEmissions", "material.gradientCount",
                    "material.gradientPositions", "material.gradientMidpoints", "material.gradientCurve"]
        ) {
            VStack(spacing: 1) {
                GradientHistogramView(readout: state.viewport.driverReadout)
                GradientRampEditor(
                    state: state,
                    isDroppingPhoto: $isDroppingPhoto,
                    onPhotoDrop: handlePhotoDrop,
                    onDrag: drag
                )
            }
            .overlay(alignment: .top) {
                // The eyedropper's tick, from the histogram's top to the foot of the ramp's bar.
                GradientRampTick(viewport: state.viewport)
                    .frame(height: GradientHistogramView.height + 1
                           + GradientRampEditor.diamondTrackHeight + GradientRampEditor.barHeight)
            }
            // The eyedropper works on the ramp in view: it goes off with it (another tab, a
            // collapsed section), so no click in the picture adds a stop nobody sees.
            .onDisappear { state.viewport.eyedropperIsOn = false }
            .marked("material.gradientColours", "material.gradientEmissions", "material.gradientCount",
                    "material.gradientPositions", "material.gradientMidpoints")

            HStack(spacing: 6) {
                Text("Curve")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ControlPicker(
                    "Gradient curve",
                    selection: Binding<Material.GradientCurve>(
                        get: { state.scene.material.gradientCurve },
                        set: { newValue in
                            FileMenu.afterEditing {
                                state.set(\.material.gradientCurve, to: newValue, actionName: "Change Gradient Curve")
                            }
                        }
                    ),
                    Material.GradientCurve.allCases,
                    title: \.name
                )
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
            }
            .help("How colors blend between stops: Smooth (soft S-curve), Linear (even blend), or Step (hard bands cut at each midpoint).")
            .marked("material.gradientCurve")

            if !state.filtersInspector {
                HStack(spacing: 6) {
                    ControlButton("Reverse", systemImage: "arrow.left.arrow.right") {
                        FileMenu.afterEditing { reverseGradient() }
                    }
                    .help("Reverse the gradient stops, positions, and midpoints, keeping each stop's emission paired.")

                    ControlButton("Tune", isOn: showsGradientTune, action: {
                        FileMenu.afterEditing { showsGradientTune.toggle() }
                    }) {
                        Label("Tune", systemImage: "slider.horizontal.3")
                            .foregroundStyle(showsGradientTune ? Color.accentColor : Color.primary)
                    }
                    .help("Show or hide inline Hue, Saturation, and Lightness adjustments across all active gradient colors in Oklab.")

                    ControlButton("Eyedropper", isOn: state.viewport.eyedropperIsOn, action: {
                        FileMenu.afterEditing { state.viewport.eyedropperIsOn.toggle() }
                    }) {
                        // The icon alone: with a word beside it the row's three buttons and the
                        // stop count don't fit the inspector's narrowest width.
                        Image(systemName: "eyedropper")
                            .foregroundStyle(state.viewport.eyedropperIsOn ? Color.accentColor : Color.primary)
                            .accessibilityLabel("Eyedropper")
                    }
                    .help("Eyedropper: pick on the fractal. While on, the pointer over the picture shows on the ramp where that surface gets its color. Click to add a color stop there, or to light up the stop already there; Shift-click always adds. Drags still move the camera. Press Escape or click again to switch off.")

                    Spacer(minLength: 4)

                    Text("\(material.gradientCount)/\(Material.gradientColourCount)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                        .accessibilityLabel("\(material.gradientCount) of \(Material.gradientColourCount) stops")
                }
                .controlSize(.small)

                if showsGradientTune {
                    GradientTuneView(state: state)
                        .environment(\.controlSection, "Tune Gradient")
                }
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
                                state.change(\.material,
                                             actionName: newValue ? "Clamp Gradient" : "Wrap Gradient") {
                                    $0.setGradientClamp(newValue)
                                }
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
                    colourTile("Top color", title: "Top Color", \.material.top, range: Material.colourRange,
                               help: "A color laid on surfaces that face up, like snow on ledges. Slope amount and Slope angle say how much.")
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

    /// Writes a curated 3D palette as one undo step: its colours, emissions and optional metallic
    /// veins, or with Colors Only on its colours alone.
    func applyGradientSet(_ set: GradientSet) {
        let coloursOnly = state.workspace.appliesColoursOnly
        state.change(\.material, actionName: "\(set.name) Gradient") {
            $0.applyGradientSet(set, coloursOnly: coloursOnly)
        }
    }

    func applyHarmonizedGradient() {
        applyPlainGradient(Material.harmonizedGradient(), actionName: "Harmonize Gradient")
    }

    /// Replaces the gradient's colours and clears any active stop emissions or palette metallic
    /// veins; with Colors Only on, both stay.
    private func applyPlainGradient(_ colours: [SIMD3<Double>], actionName: String) {
        let coloursOnly = state.workspace.appliesColoursOnly
        state.change(\.material, actionName: actionName) {
            $0 = $0.clamped()
            guard !coloursOnly else { return $0.recolourGradient(colours) }
            $0.applyGradient(colours)
            $0.gradientEmissions = Array(repeating: 0, count: Material.gradientColourCount)
            $0.removePaletteVeins()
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
        let read = state.beginPhotoPaletteRead()
        guard url.isFileURL else { return applyPhotoColours(nil, of: read) }
        Task.detached(priority: .userInitiated) {
            let colours = PhotoPaletteExtractor.extract(from: url)
            await MainActor.run {
                applyPhotoColours(colours, of: read)
            }
        }
    }

    /// The colors read from a photo, into the gradient: only while `read` is still the current
    /// one (`AppState+PhotoPalette`), so a photo slow to read never recolors a scene, a key or
    /// an undone state it wasn't chosen for.
    @MainActor
    private func applyPhotoColours(_ colours: [SIMD3<Double>]?, of read: Int) {
        guard state.isCurrentPhotoPaletteRead(read) else { return }
        guard let colours else {
            state.viewport.showNotice("Could not read image for palette", duration: .seconds(2.2))
            return
        }
        FileMenu.afterEditing {
            // Asked again: this runs a turn of the main queue later.
            guard state.isCurrentPhotoPaletteRead(read) else { return }
            applyPlainGradient(colours, actionName: "Palette from Photo")
        }
    }

    private func handlePhotoDrop(_ providers: [NSItemProvider]) -> Bool {
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) {
            let read = state.beginPhotoPaletteRead()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else {
                    url = item as? URL
                }
                let colours = url.flatMap { PhotoPaletteExtractor.extract(from: $0) }
                Task { @MainActor in
                    applyPhotoColours(colours, of: read)
                }
            }
            return true
        }
        if let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }) {
            let read = state.beginPhotoPaletteRead()
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                let colours = data.flatMap { PhotoPaletteExtractor.extract(from: $0) }
                Task { @MainActor in
                    applyPhotoColours(colours, of: read)
                }
            }
            return true
        }
        return false
    }

    static let emissionHelp = "Light this color gives off on its own, illuminating nearby surfaces. 0: none. Higher: a brighter glow."
}
