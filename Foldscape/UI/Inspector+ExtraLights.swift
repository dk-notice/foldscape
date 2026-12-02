import SwiftUI

/// Extra lights beside the sun (step 23a): up to three, each a directional light or a headlight.
/// A row of numbered buttons picks the one shown; + adds one, − removes the one shown. Every
/// change is one undo step (through `AppState.set`).
extension Inspector {
    var extraLightsSection: some View {
        InspectorSection(title: "Extra Lights", isExpanded: $showsExtraLights,
                         reset: { state.set(\.lighting.lights, to: [], actionName: "Remove Extra Lights") }) {
            LabeledContent("Lights") {
                HStack(spacing: 6) {
                    if !state.scene.lighting.lights.isEmpty {
                        Picker("Light", selection: Binding(get: { state.shownLightIndex ?? 0 },
                                                           set: { state.selectedLight = $0 })) {
                            ForEach(state.scene.lighting.lights.indices, id: \.self) { index in
                                Text("\(index + 1)").tag(index)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                    }
                    Button { FileMenu.afterEditing { state.addLight(.directional) } } label: {
                        Image(systemName: "plus")
                    }
                    .help("Add a directional light: a fill light opposite the sun, a third as bright")
                    .accessibilityLabel("Add Light")
                    .disabled(!state.canAddLight)
                    Button { FileMenu.afterEditing { state.addLight(.headlight) } } label: {
                        Image(systemName: "flashlight.on.fill")
                    }
                    .help("Add a headlight: a light at the camera that reaches crevices and insides")
                    .accessibilityLabel("Add Headlight")
                    .disabled(!state.canAddLight)
                    if let index = state.shownLightIndex {
                        Button { FileMenu.afterEditing { state.removeLight(at: index) } } label: {
                            Image(systemName: "minus")
                        }
                        .help("Remove light \(index + 1)")
                        .accessibilityLabel("Remove Light")
                    }
                }
                .controlSize(.small)
            }
            if let index = state.shownLightIndex {
                extraLightRows(index)
            } else {
                LabeledContent("") {
                    Text("+ adds a fill light opposite the sun; the flashlight adds a headlight at the camera, for crevices.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder private func extraLightRows(_ index: Int) -> some View {
        let light = state.scene.lighting.lights[index]
        LabeledContent("Kind") {
            Text(light.kind == .headlight ? "Headlight, at the camera" : "Directional")
                .foregroundStyle(.secondary)
        }
        if light.kind == .directional {
            angleRow("Azimuth", value: lightValue(index, \.azimuth, actionName: "Change Light Azimuth") {
                $0.clamped(to: Lighting.sunAzimuthRange)
            })
            angleRow("Elevation", value: lightValue(index, \.elevation, actionName: "Change Light Elevation") {
                $0.clamped(to: Lighting.sunElevationRange)
            })
            LabeledContent("") {
                Toggle("Follows camera", isOn: Binding(
                    get: { light.followsCamera },
                    set: { follows in FileMenu.afterEditing { setLightFollowsCamera(index, follows) } }))
                    .help("Turn this light with the camera as it orbits. Azimuth is then measured from the camera: 0 is behind it.")
            }
            numberRow("Size", value: lightValue(index, \.size, actionName: "Change Light Size") {
                $0.clamped(to: Lighting.sunSizeRange)
            }, slider: 0...15, unit: "°", actionName: "Change Light Size")
        }
        numberRow("Brightness", value: lightValue(index, \.brightness, actionName: "Change Light Brightness") {
            $0.clamped(to: Light.brightnessRange)
        }, slider: 0...8, actionName: "Change Light Brightness")
        LabeledContent("Color") {
            ColourSwatch(label: "Light Color", colour: light.colour,
                         set: { colour in
                             updateLight(index, actionName: "Change Light Color") {
                                 $0.colour = colour.clampedComponents(to: Lighting.colourRange)
                             }
                         },
                         onDrag: drag("Change Light Color"))
        }
    }

    /// One number of light `index`. Reads and writes check the index, since a light can go
    /// (undo, another key) while a box still holds its binding.
    private func lightValue(_ index: Int, _ keyPath: WritableKeyPath<Light, Double>, actionName: String,
                            clamp: @escaping (Double) -> Double) -> Binding<Double> {
        Binding(get: {
                    let lights = state.scene.lighting.lights
                    return lights.indices.contains(index) ? lights[index][keyPath: keyPath] : 0
                },
                set: { value in updateLight(index, actionName: actionName) { $0[keyPath: keyPath] = clamp(value) } })
    }

    private func updateLight(_ index: Int, actionName: String, _ change: (inout Light) -> Void) {
        var lights = state.scene.lighting.lights
        guard lights.indices.contains(index) else { return }
        change(&lights[index])
        state.set(\.lighting.lights, to: lights, actionName: actionName)
    }

    /// Leaves the light where it is in the picture, as the sun's switch does.
    private func setLightFollowsCamera(_ index: Int, _ follows: Bool) {
        let yaw = state.scene.camera.yaw
        updateLight(index, actionName: follows ? "Light Follows Camera" : "Light Fixed in World") {
            $0 = $0.withFollowingCamera(follows, cameraYaw: yaw)
        }
    }
}
