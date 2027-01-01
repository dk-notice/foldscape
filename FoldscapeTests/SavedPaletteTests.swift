import Foundation
import simd
import Testing
@testable import Foldscape

/// Saved palettes (step 70d): what a palette file keeps, what applying one changes, and the
/// Palettes folder.
@Suite(.tags(.model))
struct SavedPaletteTests {
    /// A gradient nothing like the default: three stops off the even spacing, a Step curve, a
    /// moved midpoint and a glowing stop, on a material whose source and drivers are changed too.
    private static var edited: Material {
        var material = Material()
        material.applyGradient([[0.8, 0.1, 0.1], [0.1, 0.6, 0.2], [0.1, 0.2, 0.7]])
        material.gradientPositions[1] = 0.2
        material.gradientPositions[2] = 0.9
        material.gradientMidpoints[0] = 0.3
        material.gradientCurve = .step
        material.gradientEmissions[1] = 4
        material.gradientSource = .crease
        material.metalDriver.source = .crease
        material.roughness = 0.3
        return material.clamped()
    }

    private static func temporaryLibrary() -> (PaletteLibrary, trashed: URL) {
        let base = FileManager.default.temporaryDirectory.appending(path: "FoldscapePaletteTests-\(UUID().uuidString)")
        let trash = base.appending(path: "Trash")
        let library = PaletteLibrary(folder: base.appending(path: "Palettes"), trashItem: { url in
            try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
            let target = trash.appending(component: url.lastPathComponent)
            try FileManager.default.moveItem(at: url, to: target)
            return target
        })
        return (library, trash)
    }

    /// A palette's file must hold everything `Material.takePalette` moves: a ramp setting added
    /// to one and not to `SavedPalette`'s keys would be lost from every saved palette. The
    /// material has every setting changed, so a new setting is changed here too.
    @Test func aPaletteFileHoldsEverythingTakePaletteMoves() throws {
        let source = EverySettingTests.changed.material
        var straight = Material()
        straight.takePalette(from: SavedPalette(name: "All", from: source).material)
        let read = try SavedPalette(name: "All", fileData: SavedPalette(name: "All", from: source).fileData())
        var throughTheFile = Material()
        throughTheFile.takePalette(from: read.material)
        #expect(throughTheFile == straight)
        // And the ramp in it is the changed one, not the default's: the check above is not empty.
        #expect(straight.gradientCurve == source.gradientCurve)
        #expect(straight.gradientMidpoints != Material().gradientMidpoints)
    }

    @Test func aPaletteFileKeepsTheRampAndGlowAndNothingElse() throws {
        let palette = SavedPalette(name: "Reef", from: Self.edited)
        let data = try palette.fileData()
        let read = try SavedPalette(name: "Reef", fileData: data)
        #expect(read == palette)

        // A scene with a source, a driver and a finish of its own.
        var scene = Material()
        scene.gradientSource = .curvature
        scene.roughnessDriver.source = .curvature
        scene.roughness = 0.5
        let before = scene
        scene.applySavedPalette(read)
        let edited = Self.edited
        #expect(scene.gradientCount == 3)
        #expect(scene.gradientColours.prefix(3) == edited.gradientColours.prefix(3))
        #expect(scene.gradientPositions.prefix(3) == edited.gradientPositions.prefix(3))
        #expect(scene.gradientMidpoints[0] == 0.3)
        #expect(scene.gradientCurve == .step)
        #expect(scene.gradientEmissions[1] == 4)
        // The scene's own source, drivers and finish are not the palette's to set.
        #expect(scene.gradientSource == before.gradientSource)
        #expect(scene.roughnessDriver == before.roughnessDriver)
        #expect(scene.metalDriver == before.metalDriver)
        #expect(scene.roughness == before.roughness)
        // And the file names none of them.
        let text = try #require(String(data: data, encoding: .utf8))
        let stored = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let keys = try #require(stored["palette"] as? [String: Any])
        // Three stops in use: three colours, not the eight a material carries.
        #expect((keys["gradientColours"] as? [Any])?.count == 3)
        #expect((keys["gradientEmissions"] as? [Any])?.count == 3)
        #expect(!text.contains("gradientSource"))
        #expect(!text.contains("Driver"))
        #expect(!text.contains("roughness"))
    }

    @Test func coloursOnlyKeepsTheScenesStopsCurveAndGlow() {
        var scene = Material()
        scene.applyGradient([[0.5, 0.5, 0.5], [0.2, 0.2, 0.2], [0.7, 0.7, 0.7]])
        scene.gradientPositions[1] = 0.6
        scene.gradientEmissions[0] = 2
        scene = scene.clamped()
        let before = scene
        scene.applySavedPalette(SavedPalette(name: "Reef", from: Self.edited), coloursOnly: true)
        #expect(scene.gradientColours.prefix(3) == Self.edited.gradientColours.prefix(3))
        #expect(scene.gradientPositions == before.gradientPositions)
        #expect(scene.gradientCurve == before.gradientCurve)
        #expect(scene.gradientEmissions == before.gradientEmissions)
    }

    @Test func evenStopsAreSpacedForTheScenesOwnWrapOrClamp() {
        var source = Material()
        source.applyGradient([[0.8, 0.1, 0.1], [0.1, 0.6, 0.2], [0.1, 0.2, 0.7]])
        let palette = SavedPalette(name: "Even", from: source)   // saved in Wrap: 0, 1/3, 2/3

        var clampScene = Material()
        clampScene.gradientClamp = true
        clampScene.applySavedPalette(palette)
        #expect(clampScene.hasUniformGradientPositions(forClamped: true))   // 0, 1/2, 1
        #expect(clampScene.gradientClamp)

        // Stops that were moved are kept where they were, whatever the scene's mode.
        var movedScene = Material()
        movedScene.gradientClamp = true
        movedScene.applySavedPalette(SavedPalette(name: "Reef", from: Self.edited))
        #expect(movedScene.gradientPositions.prefix(3) == [0, 0.2, 0.9])
    }

    @Test func aFileFromOutsideIsClampedOrRefused() throws {
        // Out-of-range numbers, too many colours and an unknown curve: read, and clamped.
        let wild = """
        {"format": "foldscape-palette", "palette": {
          "gradientColours": [[9, -3, 0.5], [0.2, 0.2, 0.2]], "gradientCount": 99,
          "gradientPositions": [-4, 7], "gradientMidpoints": [50], "gradientEmissions": [1e9],
          "gradientCurve": "wobbly"}}
        """
        let palette = try SavedPalette(name: "Wild", fileData: Data(wild.utf8))
        let material = palette.material
        #expect(material == material.clamped())
        #expect(Material.gradientCountRange.contains(material.gradientCount))
        #expect(material.gradientColours.allSatisfy { colour in
            (0..<3).allSatisfy { Material.colourRange.contains(colour[$0]) }
        })
        #expect(material.gradientEmissions.allSatisfy(Material.emissionRange.contains))
        #expect(material.gradientPositions.allSatisfy { (0...1).contains($0) })

        // A scene file, other JSON, text that isn't JSON and a file far too big are not palettes.
        let scene = try SceneFile.data(for: SceneModel())
        #expect(throws: (any Error).self) { try SavedPalette(name: "Scene", fileData: scene) }
        #expect(throws: (any Error).self) { try SavedPalette(name: "Other", fileData: Data(#"{"format": "something"}"#.utf8)) }
        #expect(throws: (any Error).self) { try SavedPalette(name: "Junk", fileData: Data("not json".utf8)) }
        let huge = Data(repeating: UInt8(ascii: " "), count: SavedPalette.largestFile + 1)
        #expect(throws: SavedPalette.FileError.notAPalette) { try SavedPalette(name: "Huge", fileData: huge) }
    }

    @Test func theFolderSavesListsRenamesReplacesAndTrashes() throws {
        let (library, trash) = Self.temporaryLibrary()
        defer { try? FileManager.default.removeItem(at: library.folder.deletingLastPathComponent()) }
        #expect(library.palettes().isEmpty)   // no folder yet

        try library.save(Self.edited, named: "Reef")
        try library.save(Material(), named: "Ash/Bone")   // a slash can't be in a file name
        #expect(library.palettes().map(\.name) == ["Ash-Bone", "Reef"])
        #expect(library.palettes()[1] == SavedPalette(name: "Reef", from: Self.edited))

        // A name already taken, whatever its capitals, is refused until told to replace.
        #expect(throws: PaletteLibrary.LibraryError.alreadyExists("Reef")) {
            try library.save(Material(), named: "reef")
        }
        #expect(library.palettes()[1].colours == SavedPalette(name: "Reef", from: Self.edited).colours)
        try library.save(Material(), named: "Reef", replace: true)
        #expect(library.palettes()[1] == SavedPalette(name: "Reef", from: Material()))
        #expect(throws: PaletteLibrary.LibraryError.emptyName) { try library.save(Material(), named: " . ") }

        // Renaming: not onto another palette, not to nothing, not one that isn't there.
        #expect(throws: PaletteLibrary.LibraryError.alreadyExists("ash-bone")) {
            try library.rename("Reef", to: "ash-bone")
        }
        #expect(throws: PaletteLibrary.LibraryError.emptyName) { try library.rename("Reef", to: "  ") }
        #expect(throws: PaletteLibrary.LibraryError.notFound("Gone")) { try library.rename("Gone", to: "Here") }
        #expect(throws: PaletteLibrary.LibraryError.notFound("../Reef")) { try library.delete("../Reef") }
        #expect(try library.rename("Reef", to: "Lagoon") == "Lagoon")
        #expect(library.palettes().map(\.name) == ["Ash-Bone", "Lagoon"])

        // Deleting moves the file to the Trash; files that aren't palettes are passed over.
        try library.delete("Lagoon")
        #expect(FileManager.default.fileExists(atPath: trash.appending(component: "Lagoon.json").path))
        try Data("not json".utf8).write(to: library.folder.appending(component: "Broken.json"))
        try SceneFile.data(for: SceneModel()).write(to: library.folder.appending(component: "A Scene.json"))
        try Data("notes".utf8).write(to: library.folder.appending(component: "Notes.txt"))
        // A link is not read, whatever it points at: its own size says nothing of the target's.
        try FileManager.default.createSymbolicLink(
            at: library.folder.appending(component: "Linked.json"),
            withDestinationURL: library.folder.appending(component: "Ash-Bone.json"))
        #expect(library.palettes().map(\.name) == ["Ash-Bone"])

        // Replacing writes the palette's own file, even one named as Save never would.
        let odd = library.folder.appending(component: "Misc..json")
        try SavedPalette(name: "Misc.", from: Material()).fileData().write(to: odd)
        try library.replace("Misc.", with: Self.edited)
        #expect(library.palettes().map(\.name) == ["Ash-Bone", "Misc."])
        #expect(library.palettes()[1] == SavedPalette(name: "Misc.", from: Self.edited))
        #expect(throws: PaletteLibrary.LibraryError.notFound("Gone")) { try library.replace("Gone", with: Material()) }
    }

    @MainActor
    @Test func theListFollowsTheFolder() throws {
        let (library, _) = Self.temporaryLibrary()
        defer { try? FileManager.default.removeItem(at: library.folder.deletingLastPathComponent()) }
        let palettes = SavedPalettesState(library: library)
        try palettes.save(Self.edited, named: "Reef")
        #expect(palettes.palettes.map(\.name) == ["Reef"])
        #expect(throws: PaletteLibrary.LibraryError.alreadyExists("Reef")) {
            try palettes.save(Material(), named: "Reef")
        }
        try palettes.rename("Reef", to: "Lagoon")
        #expect(palettes.palettes.map(\.name) == ["Lagoon"])
        // A file added in Finder shows after a reload; one deleted there is no error to delete.
        try library.save(Material(), named: "Ash")
        palettes.reload()
        #expect(palettes.palettes.map(\.name) == ["Ash", "Lagoon"])
        try FileManager.default.removeItem(at: library.folder.appending(component: "Ash.json"))
        try palettes.delete("Ash")
        #expect(palettes.palettes.map(\.name) == ["Lagoon"])
        // A palette file named just ".json" has no name to show, rename or delete by: not listed.
        try SavedPalette(name: "", from: Self.edited).fileData().write(to: library.folder.appending(component: ".json"))
        palettes.reload()
        #expect(palettes.palettes.map(\.name) == ["Lagoon"])
    }

    @Test func arrowKeysStepThroughSavedThenBuiltInPalettes() {
        // Four saved palettes in 3 columns: a full row, then one tile and a gap of two.
        func step(_ index: Int, _ delta: Int) -> Int? {
            GradientSet.neighborIndex(from: index, by: delta, savedCount: 4, columns: 3, builtInCount: 6)
        }
        #expect(step(0, -1) == nil)
        #expect(step(3, 1) == 4)      // right off the last saved one: the first built-in
        #expect(step(4, -1) == 3)     // and back
        #expect(step(3, 3) == 4)      // down the first column
        #expect(step(1, 3) == 3)      // down into the gap: the last saved one
        #expect(step(5, -3) == 3)     // up into the gap from the built-in row
        #expect(step(4, -3) == 3)     // up the first column
        #expect(step(4, 3) == 7)
        #expect(step(9, 1) == nil)
        #expect(step(7, 3) == nil)
        // No saved palettes: the built-in grid alone, as before.
        for index in 0..<6 {
            for delta in [-3, -1, 1, 3] {
                #expect(GradientSet.neighborIndex(from: index, by: delta, savedCount: 0, columns: 3, builtInCount: 6)
                        == GradientSet.neighborIndex(from: index, by: delta, count: 6))
            }
        }
    }
}
