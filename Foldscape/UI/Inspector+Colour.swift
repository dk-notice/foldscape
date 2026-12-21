import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The Surface tab's Color section: the colour sources of `Material` (fold planes and trap
/// banding, or the gradient; then slope), each with its colours (`ColourSwatch`) and amounts.
/// How the surface reflects is the Finish section's (`Inspector+Finish.swift`). Every change
/// goes through `AppState.set`, so it can be undone. Only the planes in use show a swatch; the
/// others keep their colours for when planes are added.
extension Inspector {
    var colourSection: some View {
        let material = state.scene.material
        return InspectorSection(title: "Color", isExpanded: $showsColour, reset: {
            state.set(\.material, to: state.scene.material.withDefaultColours(), actionName: "Reset Color")
        }, status: InspectorStatus.colour(material),
                                marks: ["material.gradientAmount", "material.planeColours", "material.planeEmissions", "material.planeFinishes",
                   "material.foldAmount", "material.foldDetail", "material.foldBlend", "material.dark", "material.light",
                   "material.gradientColours", "material.gradientEmissions", "material.gradientFinishes",
                   "material.gradientCount", "material.gradientSource", "material.gradientSourceMorph",
                   "material.gradientClamp", "material.gradientMin", "material.gradientMax",
                   "material.gradientRepeat", "material.gradientOffset",
                   "material.top", "material.topFinish", "material.slopeAmount", "material.slopeAngle"]) {
            row("Coloring", help: "Planes: patches colored by which of the shape's mirrors (its fold planes) made them. Gradient: smooth bands of color that follow the form.") {
                colouringPicker
            }
            .marked("material.gradientAmount")
            // A blend between the two (mixer, timeline, Keep Mix) shows both sets of rows.
            if material.gradientAmount < 1 || state.filtersInspector {
                row("Plane colors", help: "One color for each fold plane, the mirrors that build the shape. Each patch takes the color of the plane that shaped it most.") {
                    HStack(spacing: 4) {
                        ForEach(0..<min(state.scene.fractal.planes.count, Material.planeColourCount), id: \.self) { index in
                            planeSwatch(index)
                        }
                    }
                }
                // Only the planes in use: the list keeps a color for every plane there could be.
                .marked(["material.planeEmissions"] + (0..<min(state.scene.fractal.planes.count, Material.planeColourCount)).flatMap {
                    ["material.planeColours[\($0)]", "material.planeFinishes[\($0)]"]
                })
                numberRow("Fold color", \.material.foldAmount, range: Material.amountRange, slider: Material.amountRange,
                          help: "How strongly the plane colors show. 0: only the banding's two colors. 1: the plane colors take over, keeping the banding's light and dark.")
                    .marked("material.foldAmount")
                numberRow("Fold detail", \.material.foldDetail, range: Material.amountRange, bar: .foldDetail,
                          help: "The size of the color patches. 0: big patches, set by the first folds. 1: small patches that follow fine detail.")
                    .marked("material.foldDetail")
                numberRow("Plane blend", \.material.foldBlend, range: Material.amountRange, bar: .foldBlend,
                          help: "Softens the edges between fold-plane colors. 0: crisp hard patches. Higher: feathered mineral transitions where planes compete.")
                    .marked("material.foldBlend")
                row("Banding", help: Self.bandingHelp) {
                    HStack(spacing: 4) {
                        colourSwatch("Banding Dark", \.material.dark, range: Material.colourRange,
                                     help: "Dark: the darker banding color. " + Self.bandingHelp)
                        colourSwatch("Banding Light", \.material.light, range: Material.colourRange,
                                     help: "Light: the lighter banding color. " + Self.bandingHelp)
                    }
                }
                .marked("material.dark", "material.light")
            }
            if material.gradientAmount > 0 || state.filtersInspector { gradientRows }
            numberRow("Slope amount", \.material.slopeAmount, range: Material.amountRange, bar: .slopeAmount,
                      help: "How much of the top color covers surfaces that face up. 0: none.")
                .marked("material.slopeAmount")
            if material.slopeAmount > 0 || state.filtersInspector {
                row("Top color", help: Self.topColourHelp) { topSwatch }
                    .marked("material.top", "material.topFinish")
                numberRow("Slope angle", \.material.slopeAngle, range: Material.slopeAngleRange,
                          bar: .slopeAngle, unit: "°",
                          help: "How far from level a surface may tilt and still get the top color. Higher: it creeps further down the sides.")
                    .marked("material.slopeAngle")
            }
        }
    }

    /// Strongest plane (gradient amount 0) or Gradient (1). A blend part-way between shows a
    /// third choice, Mixed, selected. A switch rather than a pop-up: it fits the panel and shows both choices at once.
    private var colouringPicker: some View {
        Picker("Coloring", selection: Binding<Double?>(
            get: { [0, 1].contains(state.scene.material.gradientAmount) ? state.scene.material.gradientAmount : nil },
            set: { newValue in
                guard let newValue else { return }
                state.set(\.material.gradientAmount, to: newValue, actionName: "Change Coloring")
            })) {
            Text("Planes").tag(Double?.some(0))
            Text("Gradient").tag(Double?.some(1))
            // Only while a blend has left the two looks crossfaded (Keep Mix part-way).
            if ![0, 1].contains(state.scene.material.gradientAmount) { Text("Mixed").tag(Double?.none) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
    }

    /// Which structural value drives the gradient (or Mixed part-way through a Mixer/Timeline
    /// crossfade between two different sources).
    private var gradientSourcePicker: some View {
        Picker("Gradient source", selection: Binding<Material.GradientSource?>(
            get: { state.scene.material.gradientSourceMorph == nil ? state.scene.material.gradientSource : nil },
            set: { newValue in
                guard let newValue else { return }
                var material = state.scene.material
                material.gradientSource = newValue
                material.gradientSourceMorph = nil
                state.set(\.material, to: material, actionName: "Change Gradient Source")
            })) {
            ForEach(Material.GradientSource.allCases, id: \.self) { source in
                Text(source.name).tag(Material.GradientSource?.some(source))
            }
            if state.scene.material.gradientSourceMorph != nil {
                Text("Mixed").tag(Material.GradientSource?.none)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .controlSize(.small)
    }

    /// Wrap (looping ramp with Repeat & Offset) vs. Clamp (pinned Min…Max window without looping).
    private var gradientRangePicker: some View {
        Picker("Gradient range", selection: Binding<Bool>(
            get: { state.scene.material.gradientClamp },
            set: { newValue in
                state.set(\.material.gradientClamp, to: newValue, actionName: newValue ? "Clamp Gradient" : "Wrap Gradient")
            })) {
            Text("Wrap").tag(false)
            Text("Clamp").tag(true)
        }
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
                Stepper("Number of gradient colors", value: gradientCount, in: Material.gradientCountRange)
                    .labelsHidden()
            }
        }
        .marked("material.gradientColours", "material.gradientEmissions", "material.gradientFinishes", "material.gradientCount")
        row("Palettes", help: "Curated 3D-native Oklab palettes by mood, Reverse stop order, Tune Hue/Saturation/Lightness in Oklab, From planes, or extract a palette from a photo.") {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Button("Palettes…") { FileMenu.afterEditing { showsPalettes = true } }
                        .popover(isPresented: $showsPalettes, arrowEdge: .leading) {
                            PaletteBrowserPopover(
                                onApplySet: { applyGradientSet($0) },
                                onHarmonize: { applyHarmonizedGradient() },
                                onFromPhoto: { showsPalettes = false; pickPhotoForPalette() }
                            )
                        }
                    Button("Reverse") { FileMenu.afterEditing { reverseGradient() } }
                        .help("Reverse the gradient stops, keeping each stop's finish and emission paired.")
                    Button("Tune…") { FileMenu.afterEditing { showsGradientTune = true } }
                        .popover(isPresented: $showsGradientTune, arrowEdge: .leading) {
                            GradientTunePopover(state: state)
                        }
                        .help("Nudge Hue, Saturation, and Lightness across all active gradient colors in Oklab.")
                }
                HStack(spacing: 4) {
                    Button("From planes") { FileMenu.afterEditing { applyPlanesToGradient() } }
                        .help("Copy the active fold-plane colors into the gradient.")
                    Button("From Photo…") { FileMenu.afterEditing { pickPhotoForPalette() } }
                        .help("Choose an image file to extract an Oklab-balanced 3D palette.")
                }
            }
            .controlSize(.small)
        }
        row("Source", help: "What part of the shape drives the gradient: Orbit, Cavity, Creases, Curvature (crevices to worn edges), Fresnel Rim, Strata, Radial, Plane Trap, Iteration, or 3D Veining.") {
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
        var material = state.scene.material
        material.applyGradientSet(set)
        state.set(\.material, to: material, actionName: "\(set.name) Gradient")
    }

    private func applyHarmonizedGradient() {
        var material = state.scene.material.clamped()
        material.applyGradient(Material.harmonizedGradient())
        material.gradientEmissions = Array(repeating: 0, count: Material.gradientColourCount)
        material.gradientFinishes = Array(repeating: material.surfaceFinish, count: Material.gradientColourCount)
        state.set(\.material, to: material, actionName: "Harmonize Gradient")
    }

    private func reverseGradient() {
        var material = state.scene.material
        material.reverseGradient()
        state.set(\.material, to: material, actionName: "Reverse Gradient")
    }

    private func applyPlanesToGradient() {
        var material = state.scene.material
        material.applyPlaneColoursToGradient(planeCount: state.scene.fractal.planes.count)
        state.set(\.material, to: material, actionName: "Gradient from Plane Colors")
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
            state.showViewportNotice("Could not read image for palette", duration: .seconds(2.2))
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
            state.showViewportNotice("Could not read image for palette", duration: .seconds(2.2))
            return
        }
        FileMenu.afterEditing {
            var material = state.scene.material.clamped()
            material.applyGradient(colours)
            material.gradientEmissions = Array(repeating: 0, count: Material.gradientColourCount)
            material.gradientFinishes = Array(repeating: material.surfaceFinish, count: Material.gradientColourCount)
            state.set(\.material, to: material, actionName: "Palette from Photo")
        }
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
                    var material = state.scene.material.clamped()
                    material.gradientCount = newValue.clamped(to: Material.gradientCountRange)
                    state.set(\.material, to: material, actionName: "Change Number of Gradient Colors")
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
                var material = state.scene.material.clamped()
                material.gradientColours[index] = newValue.clampedComponents(to: Material.colourRange)
                state.set(\.material, to: material, actionName: actionName)
            },
            onDrag: drag(actionName),
            finish: finishEditing(\.gradientFinishes[index], title: title),
            emission: gradientEmissionEditing(index, title: title),
            stopActions: ColourSwatch.StopActions(
                canMoveLeft: index > 0,
                canMoveRight: index + 1 < count,
                canRemove: count > Material.gradientCountRange.lowerBound,
                moveLeft: {
                    FileMenu.afterEditing {
                        var material = state.scene.material
                        if material.moveGradientStop(from: index, by: -1) {
                            state.set(\.material, to: material, actionName: "Move Gradient Color Left")
                        }
                    }
                },
                moveRight: {
                    FileMenu.afterEditing {
                        var material = state.scene.material
                        if material.moveGradientStop(from: index, by: 1) {
                            state.set(\.material, to: material, actionName: "Move Gradient Color Right")
                        }
                    }
                },
                remove: {
                    FileMenu.afterEditing {
                        var material = state.scene.material
                        if material.removeGradientStop(at: index) {
                            state.set(\.material, to: material, actionName: "Remove \(title)")
                        }
                    }
                }
            ))
    }

    static let emissionHelp = "Light this color gives off on its own, illuminating nearby surfaces. 0: none. Higher: a brighter glow."

    static let bandingHelp = "Two colors, dark and light, for bands that follow the fractal's structure. Fold color lays the plane colors over them."

    static let topColourHelp = "A color laid on surfaces that face up, like snow on ledges. Slope amount and Slope angle say how much."

    /// The top color's swatch.
    private var topSwatch: some View {
        let title = "Top Color"
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: state.scene.material.top,
            set: { state.set(\.material.top, to: $0.clampedComponents(to: Material.colourRange), actionName: actionName) },
            onDrag: drag(actionName),
            finish: finishEditing(\.topFinish, title: title),
            help: Self.topColourHelp)
    }

    /// A color's own Roughness and Metal for its swatch (step 33b), or nil while the surface
    /// has one for every color. Each change is one undo step: "Change Plane 2 Color Metal".
    private func finishEditing(_ keyPath: WritableKeyPath<Material, Finish>, title: String) -> ColourSwatch.FinishEditing? {
        let material = state.scene.material.clamped()  // every list full length
        guard material.finishPerColour else { return nil }
        return ColourSwatch.FinishEditing(
            finish: material[keyPath: keyPath],
            set: { finish, name in
                var material = state.scene.material.clamped()
                material[keyPath: keyPath] = finish.clamped()
                state.set(\.material, to: material, actionName: "Change \(title) \(name)")
            },
            onDrag: { name in drag("Change \(title) \(name)") })
    }

    /// Plane `index`'s swatch. Guarded like the fold plane rows: a material that somehow has
    /// fewer colours shows the default and gains the colour when edited.
    private func planeSwatch(_ index: Int) -> some View {
        let title = "Plane \(index + 1) Color"
        let actionName = "Change \(title)"
        return ColourSwatch(
            label: title,
            colour: state.scene.material.planeColour(at: index),
            set: { newValue in
                var material = state.scene.material
                material.setPlaneColour(newValue, at: index)
                state.set(\.material, to: material, actionName: actionName)
            },
            onDrag: drag(actionName),
            finish: finishEditing(\.planeFinishes[index], title: title),
            emission: planeEmissionEditing(index, title: title))
    }

    private func planeEmissionEditing(_ index: Int, title: String) -> ColourSwatch.EmissionEditing {
        let actionName = "Change \(title) Emission"
        return ColourSwatch.EmissionEditing(
            value: state.scene.material.planeEmission(at: index),
            set: { newValue in
                var material = state.scene.material
                material.setPlaneEmission(newValue, at: index)
                state.set(\.material, to: material, actionName: actionName)
            },
            onDrag: drag(actionName))
    }

    private func gradientEmissionEditing(_ index: Int, title: String) -> ColourSwatch.EmissionEditing {
        let actionName = "Change \(title) Emission"
        return ColourSwatch.EmissionEditing(
            value: state.scene.material.clamped().gradientEmissions[index],
            set: { newValue in
                var material = state.scene.material.clamped()
                material.gradientEmissions[index] = newValue.clamped(to: Material.emissionRange)
                state.set(\.material, to: material, actionName: actionName)
            },
            onDrag: drag(actionName))
    }
}
