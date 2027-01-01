import Foundation
import Testing
@testable import Foldscape

/// Saving and loading scene files: the format, versioning, defaults for missing fields and
/// clamping of bad values. Nothing here touches the disk.
@Suite(.tags(.model))
nonisolated struct SceneFileTests {
    @Test func roundTripKeepsEveryValue() throws {
        let scene = SceneModelTests.edited
        #expect(try SceneFile.scene(from: SceneFile.data(for: scene)) == scene)
    }

    @Test func fileStartsWithFormatAndVersion() throws {
        let json = try #require(String(data: SceneFile.data(for: SceneModel()), encoding: .utf8))
        #expect(json.contains("\"format\" : \"foldscape-scene\""))
        #expect(json.contains("\"version\" : 1"))
    }

    @Test func newerVersionIsRefused() {
        let newer = SceneFile.currentVersion + 1
        let json = #"{ "format": "foldscape-scene", "version": \#(newer), "scene": { "somethingNew": true } }"#
        #expect(throws: SceneFile.ReadError.newerVersion(newer)) { try SceneFile.scene(from: Data(json.utf8)) }
    }

    @Test(arguments: [#"{ "hello": 1 }"#, "not json", #"{ "format": "something-else", "version": 1, "scene": {} }"#])
    func otherJSONIsRefused(_ json: String) {
        #expect(throws: SceneFile.ReadError.notAScene) { try SceneFile.scene(from: Data(json.utf8)) }
    }

    /// A file with a valid Foldscape header and version but a bad field reports a decoding error
    /// rather than pretending it isn't a Foldscape scene.
    @Test func damagedSceneThrowsDecodingError() {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "iterations": "many" } } }"#
        #expect(throws: DecodingError.self) { try SceneFile.scene(from: Data(json.utf8)) }
    }

    @Test func clampedReplacesNaNWithLowerBound() {
        #expect(Double.nan.clamped(to: 1...5) == 1)
        #expect(Float.nan.clamped(to: -2...3) == -2)
        #expect(SIMD3<Double>(.nan, 10, -10).clampedComponents(to: -1...1) == [-1, 1, -1])
    }

    /// Missing fields keep today's defaults.
    @Test func missingFieldsKeepDefaults() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5 } } }"#
        let scene = try SceneFile.scene(from: Data(json.utf8))
        var expected = SceneModel()
        expected.fractal.scale = 2.5
        #expect(scene == expected)
    }

    /// A shape morph (step 12b) is written only when there is one, so single shapes save exactly
    /// as before; no preset has one.
    @Test func noMorphIsNotWritten() throws {
        let json = String(decoding: try SceneFile.data(for: SceneModel()), as: UTF8.self)
        #expect(json.contains("shapeMorph") == false)
        for preset in PresetLibrary.standard.builtInPresets() {
            #expect(preset.scene.fractal.shapeMorph == nil, "\(preset.name)")
        }
    }

    /// Out of range: at or below 0 the morph goes, at or above 1 the second shape takes over.
    /// Damaged: dropped, the rest of the fractal kept.
    @Test func badMorphIsClampedOrDropped() throws {
        func fractal(_ morph: String) throws -> Fractal {
            let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "scale": 2.5, "#
                + #""shapeMorph": "# + morph + " } } }"
            return try SceneFile.scene(from: Data(json.utf8)).fractal
        }
        let over = try fractal(#"{ "amount": 7, "shape": { "kind": "ring", "size": 9 } }"#)
        #expect(over.shapeMorph == nil && over.shape == BaseShape(kind: .ring, size: BaseShape.sizeRange.upperBound))
        #expect(try fractal(#"{ "amount": -1, "shape": { "kind": "ring" } }"#).shapeMorph == nil)
        let damaged = try fractal(#"{ "amount": "half" }"#)
        #expect(damaged.shapeMorph == nil && damaged.scale == 2.5)
        let fine = try fractal(#"{ "amount": 0.4, "shape": { "kind": "ring" } }"#)
        #expect(fine.shapeMorph == ShapeMorph(shape: BaseShape(kind: .ring), amount: 0.4))
    }

    /// Presets with plain box shapes and no megastructure options keep the plain stack (no extended
    /// shader), while Fossil Reliquary keeps its box and sphere folds.
    @Test func olderPresetsKeepThePlainStack() throws {
        let plainNames: Set = [
            "Bioluminescent Cavern", "Brain Coral", "Fossil Reliquary",
            "Fractal Dodecahedron", "Sierpinski Octahedron",
        ]
        let presets = PresetLibrary.standard.builtInPresets()
        let plain = presets.filter { plainNames.contains($0.name) }
        #expect(plain.count == plainNames.count)
        for preset in plain {
            #expect(preset.scene.fractal.usesExtendedStack == false, "\(preset.name)")
        }
        let reliquary = try #require(presets.first { $0.name == "Fossil Reliquary" })
        #expect(reliquary.scene.fractal.boxFold && reliquary.scene.fractal.sphereFold)
    }

    @Test func fileWithoutLensHasPinhole() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lens": { "focus": 3 } } }"#
        #expect(try SceneFile.scene(from: Data(json.utf8)).lens == Lens(aperture: 0, focus: 3))
        let old = #"{ "format": "foldscape-scene", "version": 1, "scene": { "material": {} } }"#
        #expect(try SceneFile.scene(from: Data(old.utf8)).lens == Lens())
    }

    /// Missing post settings use defaults; an unknown tone map name falls back to the default and exposure is clamped.
    @Test func badPostIsClampedOnLoad() throws {
        let missing = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lens": {} } }"#
        #expect(try SceneFile.scene(from: Data(missing.utf8)).post == Post())
        let partial = #"{ "format": "foldscape-scene", "version": 1, "scene": { "post": { "toneMap": "filmic" } } }"#
        #expect(try SceneFile.scene(from: Data(partial.utf8)).post == Post(toneMap: .filmic))
        let odd = #"{ "format": "foldscape-scene", "version": 1, "scene": { "post": { "toneMap": "future", "exposure": 99 } } }"#
        let post = try SceneFile.scene(from: Data(odd.utf8)).post
        #expect(post.toneMap == Post().toneMap)
        #expect(post.exposure == Post.exposureRange.upperBound)
    }

    @Test func badLensIsClampedOnLoad() throws {
        let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lens": { "aperture": -1, "focus": 0 } } }"#
        let lens = try SceneFile.scene(from: Data(json.utf8)).lens
        #expect(lens.aperture == 0)
        #expect(lens.focus == Lens.focusRange.lowerBound)
        let wide = #"{ "format": "foldscape-scene", "version": 1, "scene": { "lens": { "aperture": 9, "focus": 1e9 } } }"#
        let clamped = try SceneFile.scene(from: Data(wide.utf8)).lens
        #expect(clamped == Lens(aperture: Lens.apertureRange.upperBound, focus: Lens.focusRange.upperBound))
    }

    /// Light and material values that would break the picture: colours past 1, negative
    /// brightness, bounces outside 1–8.
    @Test func badLightingIsClampedOnLoad() throws {
        let json = #"""
        { "format": "foldscape-scene", "version": 1, "scene": {
            "lighting": { "sunAzimuth": 270, "sunElevation": 200, "sunSize": -1, "sunBrightness": -5, "sunColour": [2, 0.5, -1],
                          "skyBrightness": 99, "bounces": 50 },
            "material": { "slopeAngle": 0, "gradientColours": [[0.5, 2, 0.5]],
                          "gradientCount": 9, "gradientRepeat": 0, "gradientOffset": -1, "roughness": -0.5, "metal": 7,
                          "coat": 4, "coatRoughness": -2 } } }
        """#
        let scene = try SceneFile.scene(from: Data(json.utf8))
        #expect(scene.lighting.sunAzimuth == -90)
        #expect(scene.lighting.sunElevation == 90)
        #expect(scene.lighting.sunSize == 0)
        #expect(scene.lighting.sunBrightness == 0)
        #expect(scene.lighting.sunColour == [1, 0.5, 0])
        #expect(scene.lighting.skyBrightness == Lighting.skyBrightnessRange.upperBound)
        #expect(scene.lighting.bounces == 8)
        #expect(scene.material.slopeAngle == Material.slopeAngleRange.lowerBound)
        #expect(scene.material.gradientColours.count == Material.gradientColourCount)
        #expect(scene.material.gradientColours[0] == [0.5, 1, 0.5])
        #expect(scene.material.gradientColours[1] == Material.defaultGradientColours[1])
        #expect(scene.material.gradientCount == Material.gradientCountRange.upperBound)
        #expect(scene.material.gradientRepeat == Material.gradientRepeatRange.lowerBound)
        #expect(scene.material.gradientOffset == 0)
        #expect(scene.material.roughness == 0)
        #expect(scene.material.metal == 1)
        #expect(scene.material.coat == 1)
        #expect(scene.material.coatRoughness == 0)
    }

    /// The values state.md warned about: pitch ±90° (NaN rays), negative iterations (crash),
    /// scale < 1 (broken estimate), plus too many planes and unnormalized normals.
    @Test func badValuesAreClampedOnLoad() throws {
        let json = #"""
        { "format": "foldscape-scene", "version": 1, "scene": {
            "camera": { "pitch": 90, "distance": -3, "fieldOfView": 500, "yaw": 540 },
            "fractal": { "iterations": -4, "scale": 0.5, "shape": { "size": 0 },
                         "planes": [ { "normal": [2, 0, 0] }, { "normal": [0, 0, 0] }, { "normal": [0, 3, 4] },
                                     { "normal": [1, 0, 0] }, { "normal": [1, 0, 0] }, { "normal": [1, 0, 0] },
                                     { "normal": [1, 0, 0] }, { "normal": [1, 0, 0] }, { "normal": [1, 0, 0] } ],
                         "postTransform": { "translation": [9, 0, -9] } } } }
        """#
        let scene = try SceneFile.scene(from: Data(json.utf8))
        #expect(scene.camera.pitch == OrbitCamera.pitchLimit)
        #expect(scene.camera.distance == OrbitCamera.distanceRange.lowerBound)
        #expect(scene.camera.fieldOfView == OrbitCamera.fieldOfViewRange.upperBound)
        #expect(abs(scene.camera.yaw) == 180)
        #expect(scene.fractal.iterations == 0)
        #expect(scene.fractal.scale == Fractal.scaleRange.lowerBound)
        #expect(scene.fractal.shape.size == BaseShape.sizeRange.lowerBound)
        #expect(scene.fractal.planes.count == 7)
        #expect(scene.fractal.planes[0].normal == [1, 0, 0])
        #expect(scene.fractal.planes[1].normal == [1, 0, 0])  // a zero vector can't be a plane
        #expect(scene.fractal.planes[2].normal == [0, 0.6, 0.8])
        #expect(scene.fractal.postTransform.translation == [2, 0, -2])
    }

    /// The box fold's limit stays where it reaches the shape and keeps something of it; the
    /// sphere fold's inner radius is never bigger than its outer one (step 47a).
    @Test func badBoxAndSphereFoldsAreClampedOnLoad() throws {
        let json = #"""
        { "format": "foldscape-scene", "version": 1, "scene": {
            "fractal": { "boxFold": true, "boxFoldLimit": 0, "sphereFold": true,
                         "sphereInnerRadius": 3, "sphereOuterRadius": 2 } } }
        """#
        let fractal = try SceneFile.scene(from: Data(json.utf8)).fractal
        #expect(fractal.boxFold && fractal.sphereFold)
        #expect(fractal.boxFoldLimit == Fractal.boxFoldLimitRange.lowerBound)
        #expect(fractal.sphereOuterRadius == 2 && fractal.sphereInnerRadius == 2)
        var tooBig = Fractal()
        tooBig.sphereOuterRadius = 99
        tooBig.sphereInnerRadius = -1
        #expect(tooBig.clamped().sphereOuterRadius == Fractal.sphereRadiusRange.upperBound)
        #expect(tooBig.clamped().sphereInnerRadius == 0)
    }

    /// Camera slots are omitted from JSON when empty, round-trip with clamping when filled, and a
    /// damaged `cameraSlots` block is reported in `leftOut` without losing the scene.
    @Test func cameraSlotsOmitWhenEmptyRoundTripAndRecoverFromDamage() throws {
        let emptyJSON = String(decoding: try SceneFile.data(for: SceneModel()), as: UTF8.self)
        #expect(emptyJSON.contains("cameraSlots") == false)

        var slots = CameraSlots()
        slots[0] = OrbitCamera(target: [0.5, -0.2, 0.1], distance: 3.0, yaw: 45, pitch: -15, fieldOfView: 50)
        slots[3] = OrbitCamera(target: [-1, 0, 0.4], distance: 1.2, yaw: -110, pitch: 40, fieldOfView: 35)
        let data = try SceneFile.data(for: SceneModel(), cameraSlots: slots)
        let loaded = try SceneFile.contents(from: data)
        #expect(loaded.cameraSlots == slots)
        #expect(loaded.leftOut.isEmpty)

        // Out-of-range slot camera values are clamped on load.
        let extreme = #"""
        { "format": "foldscape-scene", "version": 1, "scene": {},
          "cameraSlots": { "2": { "pitch": 120, "distance": -5, "yaw": 270, "fieldOfView": 400 } } }
        """#
        let clamped = try SceneFile.contents(from: Data(extreme.utf8)).cameraSlots
        let slot2 = try #require(clamped[1])
        #expect(slot2.pitch == OrbitCamera.pitchLimit)
        #expect(slot2.distance == OrbitCamera.distanceRange.lowerBound)
        #expect(slot2.yaw == -90)
        #expect(slot2.fieldOfView == OrbitCamera.fieldOfViewRange.upperBound)

        // Damaged cameraSlots block is left out without failing the scene.
        let damaged = #"{ "format": "foldscape-scene", "version": 1, "scene": {}, "cameraSlots": "not-an-object" }"#
        let recovered = try SceneFile.contents(from: Data(damaged.utf8))
        #expect(recovered.cameraSlots.isEmpty)
        #expect(recovered.leftOut.cameraSlots)
        #expect(recovered.leftOut.sentence.contains("camera slots"))
    }

    @Test func tooFewPlanesAreToppedUp() {
        var fractal = Fractal()
        fractal.planes = []
        #expect(fractal.clamped().planes == Array(FoldPlane.mengerStyle.prefix(2)))
    }

    @Test func planeOffsetsLoadClampAndSurviveAngleEdits() throws {
        // Older files have no `offset` key on a fold plane: it defaults to 0.
        let older = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "planes": [ { "normal": [1, 0, 0] }, { "normal": [0, 1, 0] } ] } } }"#
        let loadedOlder = try SceneFile.scene(from: Data(older.utf8)).fractal
        #expect(loadedOlder.planes.map(\.offset) == [0, 0])

        let outOfRange = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "planes": [ { "normal": [1, 0, 0], "offset": 9 }, { "normal": [0, 1, 0], "offset": -9 } ] } } }"#
        let clamped = try SceneFile.scene(from: Data(outOfRange.utf8)).fractal
        #expect(clamped.planes[0].offset == FoldPlane.offsetRange.upperBound)
        #expect(clamped.planes[1].offset == FoldPlane.offsetRange.lowerBound)

        var plane = FoldPlane(normal: [1, 0, 0], offset: 0.35)
        plane.azimuth = 45
        plane.elevation = 20
        #expect(plane.offset == 0.35)
    }

    /// A driver that names only its source gets its own channel's Low and High, not 0 and 1: a
    /// Roughness driver would otherwise come out upside down and a glow at a third of its strength.
    /// (The file has a `mask`, as every scene saved since step 70e-1: without one, drivers that
    /// agree would open as a mask, `MaterialMaskTests`.)
    @Test func aDriverMissingItsValuesTakesItsChannelsDefaults() throws {
        let sourceOnly = #"{"source":"curvature"}"#
        let json = #"{"mask":{},"roughnessDriver":\#(sourceOnly),"metalDriver":\#(sourceOnly),"coatDriver":\#(sourceOnly),"emissionDriver":\#(sourceOnly)}"#
        let material = try JSONDecoder().decode(Material.self, from: Data(json.utf8))
        for (driver, standard) in [(material.roughnessDriver, MaterialDriver.defaultRoughness), (material.metalDriver, .defaultMetal),
                                   (material.coatDriver, .defaultCoat), (material.emissionDriver, .defaultEmission)] {
            var expected = standard
            expected.source = .curvature
            #expect(driver == expected)
        }
    }

    @Test func defaultSceneIsAlreadyClamped() {
        #expect(SceneModel().clamped() == SceneModel())
    }

    /// Older files containing removed keys or removed enum values still open cleanly with safe defaults.
    @Test func removedFieldsAndEnumValuesDecodeSafely() throws {
        let legacy = #"""
        { "format": "foldscape-scene", "version": 1, "scene": {
            "fractal": {
                "shapeSize": 0.7,
                "shape": { "kind": "box", "size": 0.5, "cutRadius": 0.4, "cutAxis": "z" },
                "warp": { "repeatMode": "tile" }
            },
            "material": {
                "dark": [0.1, 0.1, 0.1], "light": [0.9, 0.9, 0.9],
                "foldAmount": 1, "foldDetail": 0.5, "foldBlend": 0.3, "gradientAmount": 0,
                "planeColours": [[1, 0, 0]], "planeEmissions": [2],
                "finishPerColour": true, "planeFinishes": [{ "roughness": 0.2, "metal": 1 }],
                "gradientFinishes": [{ "roughness": 0.2, "metal": 1 }],
                "topFinish": { "roughness": 0.5, "metal": 0 },
                "gradientSource": "planeTrap",
                "metalDriver": { "source": "iteration", "low": 0, "high": 1 }
            },
            "post": {
                "toneMap": "reinhard",
                "glow": { "isShown": true, "strength": 0.5, "size": 0.02, "colour": [1, 0.5, 0] }
            }
        } }
        """#
        let scene = try SceneFile.scene(from: Data(legacy.utf8))
        #expect(scene.fractal.shape == BaseShape(kind: .box, size: 0.5))
        // A kind's name in a file is its name for good (the sphere's, step 69d, as the first
        // shape and as a morph's): renamed, a saved scene would open as a box, as an unknown
        // kind does.
        func shapes(kind: String) throws -> Fractal {
            let json = #"{ "format": "foldscape-scene", "version": 1, "scene": { "fractal": { "shape": { "kind": ""#
                + kind + #"" }, "shapeMorph": { "amount": 0.4, "shape": { "kind": ""# + kind + #"" } } } } }"#
            return try SceneFile.scene(from: Data(json.utf8)).fractal
        }
        #expect(try shapes(kind: "sphere").shape.kind == .sphere && shapes(kind: "sphere").shapeMorph?.shape.kind == .sphere)
        #expect(try shapes(kind: "blob").shape.kind == .box)
        #expect(scene.fractal.warp.repeatMode == .off)
        #expect(scene.material.gradientSource == .orbit)
        #expect(!scene.material.metalDriver.isEnabled)
        #expect(scene.post.toneMap == Post().toneMap)
    }
}

/// Presets read from and write to folders the test chooses (in the temp folder), never the
/// user's real presets folder.
@Suite(.tags(.model))
struct PresetLibraryTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "FoldscapePresetTests-\(UUID().uuidString)")

    var library: PresetLibrary {
        PresetLibrary(
            builtInFolder: folder.appending(path: "builtIn"),
            userFolder: folder.appending(path: "user"),
            trashItem: Self.tempTrash(in: folder.appending(path: "Trash"))
        )
    }

    /// Moves deleted test presets into a temporary Trash folder inside `folder`, never touching
    /// the user's real `~/.Trash`.
    private static func tempTrash(in trashFolder: URL) -> @Sendable (URL) throws -> URL? {
        { url in
            let fm = FileManager.default
            try fm.createDirectory(at: trashFolder, withIntermediateDirectories: true)
            let destination = trashFolder.appending(component: "\(UUID().uuidString)-\(url.lastPathComponent)")
            try fm.moveItem(at: url, to: destination)
            return destination
        }
    }

    @Test func savedPresetComesBackByName() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try library.saveUserPreset(SceneModelTests.edited, named: "Coral / reef")
        try library.saveUserPreset(SceneModel(), named: "Arches")
        #expect(PresetLibrary.fileName(for: "..hidden") == "hidden")
        let presets = library.userPresets()
        #expect(presets.map(\.name) == ["Arches", "Coral - reef"])
        #expect(presets[1].scene == SceneModelTests.edited)
    }

    @Test func savingDuplicatePresetRefusesOverwriteUnlessReplacing() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try library.saveUserPreset(SceneModelTests.edited, named: "Pin 1")

        // Exact and case-insensitive collisions are refused without overwriting the saved preset.
        #expect(throws: PresetLibrary.LibraryError.alreadyExists("Pin 1")) {
            try library.saveUserPreset(SceneModel(), named: "Pin 1")
        }
        #expect(throws: PresetLibrary.LibraryError.alreadyExists("pin 1")) {
            try library.saveUserPreset(SceneModel(), named: "pin 1")
        }
        #expect(library.userPresets().map(\.name) == ["Pin 1"])
        #expect(library.userPresets().first?.scene == SceneModelTests.edited)

        // Passing `replace: true` overwrites the existing preset cleanly (including case variants).
        try library.saveUserPreset(SceneModel(), named: "pin 1", replace: true)
        #expect(library.userPresets().count == 1)
        #expect(library.userPresets().first?.scene == SceneModel())
    }

    @Test func unreadableFilesAreSkipped() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try library.saveUserPreset(SceneModel(), named: "Good")
        try Data("junk".utf8).write(to: library.userFolder.appending(path: "Bad.json"))
        #expect(library.userPresets().map(\.name) == ["Good"])
    }

    /// The Presets folder can hold anything (outside review of 2026-12-30, #15 and T2 #4): a
    /// file far too big to be a scene is not read into memory, and a file named just ".json"
    /// would be a preset with no name, which the menu can't show, rename or delete. A link to
    /// a scene kept elsewhere is still a preset.
    @Test func aHugeFileAndANamelessFileAreNotPresets() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let fm = FileManager.default
        try library.saveUserPreset(SceneModel(), named: "Good")
        let scene = try SceneFile.data(for: SceneModelTests.edited)
        // A scene that would read, padded past the limit: only its size keeps it out.
        let padding = Data(repeating: UInt8(ascii: " "), count: PresetLibrary.largestFile + 1 - scene.count)
        try (scene + padding).write(to: library.userFolder.appending(path: "Huge.json"))
        try scene.write(to: library.userFolder.appending(path: ".json"))
        let elsewhere = folder.appending(path: "Kept elsewhere.json")
        try scene.write(to: elsewhere)
        try fm.createSymbolicLink(at: library.userFolder.appending(path: "Linked.json"), withDestinationURL: elsewhere)
        try fm.createSymbolicLink(at: library.userFolder.appending(path: "Dangling.json"),
                                  withDestinationURL: folder.appending(path: "nothing there.json"))

        // A pipe nobody writes to: reading it would never return.
        #expect(mkfifo(library.userFolder.appending(path: "Pipe.json").path, 0o600) == 0)

        let loaded = library.loadUserPresets()
        #expect(loaded.presets.map(\.name) == ["Good", "Linked"])
        #expect(loaded.presets.last?.scene == SceneModelTests.edited)
        #expect(loaded.unreadableCount == 3)   // Huge, Dangling and Pipe; the nameless file is passed over
    }

    @Test func missingFolderMeansNoPresets() {
        #expect(library.userPresets().isEmpty)
        #expect(library.builtInPresets().isEmpty)
    }

    /// The presets shipped in the app all read, have distinct names, and need no clamping.
    @Test func builtInPresetsAllLoad() throws {
        let presets = PresetLibrary.standard.builtInPresets()
        #expect(presets.count >= 4)
        #expect(Set(presets.map(\.name)).count == presets.count)
        for preset in presets {
            #expect(preset.scene == preset.scene.clamped(), "\(preset.name)")
        }
        // Every curated museum specimen exists in the shipped built-in set.
        let names = Set(presets.map(\.name))
        #expect(PresetLibrary.museumSpecimenNames.isSubset(of: names))
    }

    @Test func renamingUserPresetUpdatesNameAndRefusesCollisions() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try library.saveUserPreset(SceneModelTests.edited, named: "First Look")
        try library.saveUserPreset(SceneModel(), named: "Second Look")

        // Colliding name (including case-insensitive collision) is refused without touching either file.
        #expect(throws: PresetLibrary.LibraryError.alreadyExists("Second Look")) {
            try library.renameUserPreset(named: "First Look", to: "Second Look")
        }
        #expect(throws: PresetLibrary.LibraryError.alreadyExists("second look")) {
            try library.renameUserPreset(named: "First Look", to: "second look")
        }
        #expect(library.userPresets().map(\.name) == ["First Look", "Second Look"])

        // Renaming to a fresh name (cleaning slashes) moves the file cleanly.
        let renamed = try library.renameUserPreset(named: "First Look", to: "Amber / Core")
        #expect(renamed == "Amber - Core")
        let presets = library.userPresets()
        #expect(presets.map(\.name) == ["Amber - Core", "Second Look"])
        #expect(presets[0].scene == SceneModelTests.edited)

        // Case-only rename of the same preset succeeds instead of colliding with itself.
        let recased = try library.renameUserPreset(named: "Amber - Core", to: "amber - core")
        #expect(recased == "amber - core")
        #expect(library.userPresets().contains(where: { $0.name == "amber - core" }))
    }

    @Test func deletingUserPresetMovesFileToTrashAndRemovesItFromLibrary() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try library.saveUserPreset(SceneModelTests.edited, named: "Temp Preset")
        #expect(library.userPresets().map(\.name) == ["Temp Preset"])

        let trashedURL = try library.deleteUserPreset(named: "Temp Preset")
        #expect(library.userPresets().isEmpty)
        let trashed = try #require(trashedURL)
        #expect(FileManager.default.fileExists(atPath: trashed.path))
        #expect(trashed.path.hasPrefix(folder.path))

        // Deleting a missing preset reports notFound cleanly.
        #expect(throws: PresetLibrary.LibraryError.notFound("Missing")) {
            try library.deleteUserPreset(named: "Missing")
        }
    }

    @Test func renameAndDeleteHandleFinderCreatedNamesAndRejectBlankOrMissingNames() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try library.saveUserPreset(SceneModel(), named: "Look 1")
        // Simulate a Finder-renamed preset with a trailing dot sitting beside "Look 1.json".
        let trailingDotURL = library.userFolder.appending(component: "Look 1..json")
        try SceneFile.data(for: SceneModelTests.edited).write(to: trailingDotURL, options: .atomic)

        // Blank, whitespace, and dot-only renames are refused instead of silently becoming "Untitled".
        #expect(throws: PresetLibrary.LibraryError.emptyName) {
            try library.renameUserPreset(named: "Look 1", to: "")
        }
        #expect(throws: PresetLibrary.LibraryError.emptyName) {
            try library.renameUserPreset(named: "Look 1", to: "   ...  ")
        }
        #expect(throws: PresetLibrary.LibraryError.notFound("No Such Preset")) {
            try library.renameUserPreset(named: "No Such Preset", to: "New Name")
        }

        // Renaming "Look 1." must rename that exact file and leave "Look 1" untouched.
        let renamed = try library.renameUserPreset(named: "Look 1.", to: "Finder Saved")
        #expect(renamed == "Finder Saved")
        let presets = library.userPresets()
        #expect(presets.map(\.name) == ["Finder Saved", "Look 1"])
        #expect(presets[0].scene == SceneModelTests.edited)
        #expect(presets[1].scene == SceneModel())

        // Recreate "Look 1." beside "Look 1" and verify Delete trashes only "Look 1.".
        try SceneFile.data(for: SceneModelTests.edited).write(to: trailingDotURL, options: .atomic)
        let trashed = try #require(try library.deleteUserPreset(named: "Look 1."))
        #expect(trashed.path.hasPrefix(folder.path))
        #expect(library.userPresets().map(\.name) == ["Finder Saved", "Look 1"])
    }

    /// Deleting a preset already removed in Finder refreshes cleanly without throwing, and a failed
    /// rename on an externally removed preset still drops the ghost tile from `userPresets`.
    @MainActor
    @Test func deletingOrRenamingExternallyRemovedPresetRefreshesUserPresets() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        try library.saveUserPreset(SceneModelTests.edited, named: "Ghost")
        let state = AppState.forTests(presetLibrary: library)
        #expect(state.studio.userPresets.map(\.name) == ["Ghost"])

        // Simulate Finder removing the file while the stale preset is still displayed.
        try FileManager.default.removeItem(at: library.userFolder.appending(component: "Ghost.json"))
        try state.studio.deleteUserPreset(named: "Ghost")
        #expect(state.studio.userPresets.isEmpty)

        // Same scenario for Rename: throws notFound, and clears the stale entry so no ghost remains.
        try library.saveUserPreset(SceneModel(), named: "Ghost Rename")
        state.studio.reloadPresets()
        #expect(state.studio.userPresets.map(\.name) == ["Ghost Rename"])
        try FileManager.default.removeItem(at: library.userFolder.appending(component: "Ghost Rename.json"))
        #expect(throws: PresetLibrary.LibraryError.notFound("Ghost Rename")) {
            try state.studio.renameUserPreset(named: "Ghost Rename", to: "Renamed")
        }
        #expect(state.studio.userPresets.isEmpty)
    }

    /// External Finder edits in the user presets folder update `StudioState.userPresets` live via
    /// `PresetFolderWatcher` without needing to deactivate/reactivate Foldscape.
    @MainActor
    @Test func folderWatcherSyncsExternalAdditionsAndDeletionsLive() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let state = AppState.forTests(presetLibrary: library)
        #expect(state.studio.userPresets.isEmpty)

        func waitForFolderEvent(matching predicate: @escaping @MainActor ([Preset]) -> Bool) async -> Bool {
            if predicate(state.studio.userPresets) { return true }
            return await withCheckedContinuation { continuation in
                var resumed = false
                let timeout = DispatchWorkItem {
                    guard !resumed else { return }
                    resumed = true
                    state.studio.onPresetFolderChange = nil
                    continuation.resume(returning: false)
                }
                state.studio.onPresetFolderChange = {
                    guard !resumed, predicate(state.studio.userPresets) else { return }
                    resumed = true
                    timeout.cancel()
                    state.studio.onPresetFolderChange = nil
                    continuation.resume(returning: true)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(120), execute: timeout)
            }
        }

        // Saving the first preset creates the folder and `reloadPresets()` attaches the watcher.
        try library.saveUserPreset(SceneModelTests.edited, named: "Live Look")
        state.studio.reloadPresets()
        #expect(state.studio.userPresets.map(\.name) == ["Live Look"])

        // External deletion in Finder should clear `userPresets` automatically.
        try FileManager.default.removeItem(at: library.userFolder.appending(component: "Live Look.json"))
        #expect(await waitForFolderEvent { $0.isEmpty })
        #expect(state.studio.userPresets.isEmpty)

        // External addition in Finder should appear automatically.
        let addedURL = library.userFolder.appending(component: "Finder Added.json")
        try SceneFile.data(for: SceneModel()).write(to: addedURL, options: .atomic)
        #expect(await waitForFolderEvent { $0.map(\.name) == ["Finder Added"] })
        #expect(state.studio.userPresets.map(\.name) == ["Finder Added"])
    }

    /// Watcher events debounce bursts into one reload, only re-read the user folder (leaving
    /// built-in presets untouched), and retry once when a half-written preset finishes shortly after.
    @MainActor
    @Test func folderWatcherDebouncesBurstsRetriesUnreadableAndSkipsBuiltInReload() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let fm = FileManager.default
        try fm.createDirectory(at: library.builtInFolder, withIntermediateDirectories: true)
        try fm.createDirectory(at: library.userFolder, withIntermediateDirectories: true)
        try SceneFile.data(for: SceneModel()).write(
            to: library.builtInFolder.appending(component: "Initial BuiltIn.preset.json"),
            options: .atomic
        )

        let state = AppState.forTests(presetLibrary: library)
        state.studio.presetRetryDelay = .milliseconds(250)
        #expect(state.studio.builtInPresets.map(\.name) == ["Initial BuiltIn"])

        // Adding a built-in file after init must not be picked up by a user-folder event.
        try SceneFile.data(for: SceneModel()).write(
            to: library.builtInFolder.appending(component: "Late BuiltIn.preset.json"),
            options: .atomic
        )

        var callbacks = 0
        var writeError: (any Error)?
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            var resumed = false
            let timeout = DispatchWorkItem {
                guard !resumed else { return }
                resumed = true
                state.studio.onPresetFolderChange = nil
                continuation.resume()
            }
            state.studio.onPresetFolderChange = {
                callbacks += 1
                if state.studio.userPresets.count == 3, !resumed {
                    resumed = true
                    timeout.cancel()
                    state.studio.onPresetFolderChange = nil
                    continuation.resume()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(120), execute: timeout)
            // Write three presets back-to-back; debounce should coalesce them into one callback.
            do {
                let data = try SceneFile.data(for: SceneModel())
                for index in 1...3 {
                    let url = library.userFolder.appending(component: "Burst \(index).json")
                    try data.write(to: url, options: .atomic)
                }
            } catch {
                writeError = error
                timeout.cancel()
                if !resumed {
                    resumed = true
                    state.studio.onPresetFolderChange = nil
                    continuation.resume()
                }
            }
        }
        if let writeError { throw writeError }
        #expect(state.studio.userPresets.map(\.name) == ["Burst 1", "Burst 2", "Burst 3"])
        #expect(callbacks == 1)
        #expect(state.studio.builtInPresets.map(\.name) == ["Initial BuiltIn"])

        // Write a half-written (invalid) JSON file; the watcher skips it on the first pass and
        // schedules one retry. Overwriting the file in-place synchronously inside that first
        // callback (no directory event on APFS, and guaranteed before the retry delay can fire)
        // must be picked up by that single follow-up retry.
        let partialURL = library.userFolder.appending(component: "Half Written.json")
        let validData = try SceneFile.data(for: SceneModelTests.edited)
        var sawMissingBeforeOverwrite = false
        var sawInitialDecodeFailure = false
        let recoveredOnRetry = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            var resumed = false
            let timeout = DispatchWorkItem {
                guard !resumed else { return }
                resumed = true
                state.studio.onPresetFolderChange = nil
                continuation.resume(returning: false)
            }
            state.studio.onPresetFolderChange = {
                guard !resumed else { return }
                if !sawInitialDecodeFailure {
                    sawInitialDecodeFailure = true
                    sawMissingBeforeOverwrite = !state.studio.userPresets.contains(where: { $0.name == "Half Written" })
                    do {
                        let handle = try FileHandle(forWritingTo: partialURL)
                        try handle.truncate(atOffset: 0)
                        try handle.write(contentsOf: validData)
                        try handle.close()
                    } catch {
                        writeError = error
                        resumed = true
                        timeout.cancel()
                        state.studio.onPresetFolderChange = nil
                        continuation.resume(returning: false)
                    }
                    return
                }
                if state.studio.userPresets.contains(where: { $0.name == "Half Written" }) {
                    resumed = true
                    timeout.cancel()
                    state.studio.onPresetFolderChange = nil
                    continuation.resume(returning: true)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(120), execute: timeout)
            do {
                try Data("{ truncated".utf8).write(to: partialURL)
            } catch {
                writeError = error
                timeout.cancel()
                if !resumed {
                    resumed = true
                    state.studio.onPresetFolderChange = nil
                    continuation.resume(returning: false)
                }
            }
        }
        if let writeError { throw writeError }
        #expect(sawInitialDecodeFailure)
        #expect(sawMissingBeforeOverwrite)
        #expect(recoveredOnRetry)
        #expect(state.studio.userPresets.first(where: { $0.name == "Half Written" })?.scene == SceneModelTests.edited)
    }

    /// Regression test (2026-12-18): `URL.deletingLastPathComponent()` appends a trailing slash,
    /// so `existingUserPresetURL` must still match when `userFolder` was created without one
    /// (as `PresetLibrary.standard` was before setting `.isDirectory`).
    @Test func renameAndDeleteWorkWhenUserFolderURLHasNoTrailingSlash() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let userPath = folder.appending(path: "user").path
        let noSlashFolder = URL(filePath: userPath, directoryHint: .notDirectory)
        #expect(noSlashFolder.absoluteString.hasSuffix("/") == false)
        let fixedLibrary = PresetLibrary(
            builtInFolder: folder.appending(path: "builtIn"),
            userFolder: noSlashFolder,
            trashItem: Self.tempTrash(in: folder.appending(path: "Trash"))
        )

        try fixedLibrary.saveUserPreset(SceneModelTests.edited, named: "Test Look")
        let renamed = try fixedLibrary.renameUserPreset(named: "Test Look", to: "Renamed Look")
        #expect(renamed == "Renamed Look")
        #expect(fixedLibrary.userPresets().map(\.name) == ["Renamed Look"])

        // Path traversal attempts stay rejected even with `.path` comparison.
        try SceneFile.data(for: SceneModel()).write(to: folder.appending(component: "sibling.json"), options: .atomic)
        #expect(throws: PresetLibrary.LibraryError.notFound("../sibling")) {
            try fixedLibrary.deleteUserPreset(named: "../sibling")
        }
        #expect(throws: PresetLibrary.LibraryError.notFound("../sibling")) {
            try fixedLibrary.renameUserPreset(named: "../sibling", to: "Escaped")
        }

        let trashed = try #require(try fixedLibrary.deleteUserPreset(named: "Renamed Look"))
        #expect(trashed.path.hasPrefix(folder.path))
        #expect(fixedLibrary.userPresets().isEmpty)
        #expect(PresetLibrary.standard.userFolder.hasDirectoryPath)
    }
}
