import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The Surface tab's Color section: the Oklab gradient and upward-facing top slope colour of
/// `Material`, each with its swatches (`ColourSwatch`) and controls. How the surface reflects is
/// the Finish section's (`Inspector+Finish.swift`). Every change goes through `AppState.set`, so
/// it can be undone.
extension Inspector {
    var colourSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Color", isExpanded: $showsColour, reset: {
            state.change(\.material, actionName: "Reset Color") { $0 = $0.withDefaultColours() }
        }, status: InspectorStatus.colour(material),
                                marks: ["material.gradientColours", "material.gradientEmissions",
                   "material.gradientCount", "material.gradientSource", "material.gradientSourceMorph",
                   "material.gradientClamp", "material.gradientMin", "material.gradientMax",
                   "material.gradientRepeat", "material.gradientOffset",
                   "material.top", "material.slopeAmount", "material.slopeAngle"]) {
            gradientRows
            numberRow("Slope amount", \.material.slopeAmount, range: Material.amountRange, bar: .slopeAmount,
                      help: "How much of the top color covers surfaces that face up. 0: none.")
                .marked("material.slopeAmount")
            if material.slopeAmount > 0 || state.filtersInspector {
                row("Top color", help: Self.topColourHelp) {
                    colourSwatch("Top Color", \.material.top, range: Material.colourRange, help: Self.topColourHelp)
                }
                    .marked("material.top")
                numberRow("Slope angle", \.material.slopeAngle, range: Material.slopeAngleRange,
                          bar: .slopeAngle, unit: "°",
                          help: "How far from level a surface may tilt and still get the top color. Higher: it creeps further down the sides.")
                    .marked("material.slopeAngle")
            }
        }
    }

    /// Which structural value drives the gradient (or Mixed part-way through a Mixer/Timeline
    /// crossfade between two different sources).
    private var gradientSourcePicker: some View {
        let sources = Material.GradientSource.allCases.map {
            ControlPicker<Material.GradientSource?>.Item(title: $0.name, value: $0)
        }
        let mixed = state.scene.material.gradientSourceMorph != nil
        return ControlPicker("Gradient source", selection: Binding<Material.GradientSource?>(
            get: { state.scene.material.gradientSourceMorph == nil ? state.scene.material.gradientSource : nil },
            set: { newValue in
                guard let newValue else { return }
                state.change(\.material, actionName: "Change Gradient Source") {
                    $0.gradientSource = newValue
                    $0.gradientSourceMorph = nil
                }
            }), items: sources + (mixed ? [.init(title: "Mixed", value: nil)] : []))
        .pickerStyle(.menu)
        .labelsHidden()
        .controlSize(.small)
    }

    /// Wrap (looping ramp with Repeat & Offset) vs. Clamp (pinned Min…Max window without looping).
    private var gradientRangePicker: some View {
        ControlPicker("Gradient range", selection: Binding<Bool>(
            get: { state.scene.material.gradientClamp },
            set: { newValue in
                state.set(\.material.gradientClamp, to: newValue, actionName: newValue ? "Clamp Gradient" : "Wrap Gradient")
            }), ["Wrap": false, "Clamp": true])
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
    }

    /// The gradient: a preview of the ramp (also a Photo Palette Drop target), its colours and
    /// how many, the curated palette browser and gradient tools, source, repeat and offset.
    @ViewBuilder private var gradientRows: some View {
        let material = state.scene.material.clamped()
        row("Gradient", help: "A preview of the gradient. Drop any image file onto this bar to extract a 3D-safe Oklab palette.") {
            GradientStrip(material: material)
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
        }
        row("Colors", help: "The gradient's colors, in order. Click a swatch to edit, reorder, or remove it (or right-click); the arrows add or remove colors at the end.") {
            HStack(spacing: 4) {
                ForEach(0..<material.gradientCount, id: \.self) { index in
                    gradientSwatch(index, colour: material.gradientColours[index], count: material.gradientCount)
                }
                Spacer(minLength: 0)
                ControlStepper("Number of gradient colors", value: gradientCount, in: Material.gradientCountRange) {
                    Text("Number of gradient colors")
                }
                    .labelsHidden()
            }
        }
        .marked("material.gradientColours", "material.gradientEmissions", "material.gradientCount")
        row("Palettes", help: "Curated 3D-native Oklab palettes by mood, Reverse stop order, Tune Hue/Saturation/Lightness in Oklab, or extract a palette from a photo.") {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    ControlButton("Palettes…", value: showsPalettes ? "open" : nil) {
                        FileMenu.afterEditing { showsPalettes.toggle() }
                    } label: {
                        Text("Palettes…")
                    }
                        .popover(isPresented: $showsPalettes, arrowEdge: .leading) {
                            PaletteBrowserPopover(
                                onApplySet: { applyGradientSet($0) },
                                onHarmonize: { applyHarmonizedGradient() },
                                onFromPhoto: { showsPalettes = false; pickPhotoForPalette() }
                            )
                            .environment(\.controlRegister, state.controlRegister)
                            .environment(\.controlSection, "Palettes")
                            .environment(\.controlIsInRows, false)
                            .environment(\.controlIsInPopover, true)
                        }
                        .onChange(of: showsPalettes) { _, open in
                            if !open { state.controlRegister?.removeSection("Palettes") }
                        }
                    ControlButton("Reverse") { FileMenu.afterEditing { reverseGradient() } }
                        .help("Reverse the gradient stops, keeping each stop's emission paired.")
                    ControlButton("Tune…", value: showsGradientTune ? "open" : nil) {
                        FileMenu.afterEditing { showsGradientTune.toggle() }
                    } label: {
                        Text("Tune…")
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
                }
                ControlButton("From Photo…") { FileMenu.afterEditing { pickPhotoForPalette() } }
                    .help("Choose an image file to extract an Oklab-balanced 3D palette.")
            }
            .controlSize(.small)
        }
        row("Source", help: "What part of the shape drives the gradient: Orbit, Cavity, Creases, Curvature (crevices to worn edges), Fresnel Rim, Strata, Radial, or 3D Veining.") {
            gradientSourcePicker
        }
        .marked("material.gradientSource", "material.gradientSourceMorph")
        row("Range", help: "Wrap loops the gradient seamlessly with Repeat and Offset. Clamp pins the first color at Min and the last at Max so outer faces stay solid without wrapping.") {
            gradientRangePicker
        }
        .marked("material.gradientClamp")
        if !material.gradientClamp || state.filtersInspector {
            numberRow("Repeat", \.material.gradientRepeat, range: Material.gradientRepeatRange, bar: .gradientRepeat,
                      help: "How often the colors repeat. Higher: narrower, busier bands.")
                .marked("material.gradientRepeat")
            numberRow("Offset", \.material.gradientOffset, range: Material.gradientOffsetRange, slider: Material.gradientOffsetRange,
                      help: "Slides the colors along the bands; 1 is a whole loop. Changed between timeline keys, it makes the colors flow over the shape.")
                .marked("material.gradientOffset")
        }
        if material.gradientClamp || state.filtersInspector {
            numberRow("Min", \.material.gradientMin, range: Material.gradientBoundRange, bar: .gradientBound,
                      help: "Driver value where the first gradient color starts; values below it hold the first color solid.")
                .marked("material.gradientMin")
            numberRow("Max", \.material.gradientMax, range: Material.gradientBoundRange, bar: .gradientBound,
                      help: "Driver value where the last gradient color ends; values above it hold the last color solid. Set below Min to invert.")
                .marked("material.gradientMax")
        }
    }

    /// Writes a curated 3D palette's colours, emissions, and optional metallic veins as one undo step.
    private func applyGradientSet(_ set: GradientSet) {
        state.change(\.material, actionName: "\(set.name) Gradient") { $0.applyGradientSet(set) }
    }

    private func applyHarmonizedGradient() {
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

    private func pickPhotoForPalette() {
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
                    state.change(\.material, actionName: "Change Number of Gradient Colors") {
                        $0 = $0.clamped()
                        $0.gradientCount = newValue.clamped(to: Material.gradientCountRange)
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
