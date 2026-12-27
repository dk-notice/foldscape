import Foundation
import simd

/// A gradient the user saved under a name to reuse in other scenes (step 70d): the ramp itself
/// (colours, how many, where the stops sit, their midpoints, the curve) and each stop's glow.
/// Not the colour source or the Roughness and Metal drivers: those belong to the scene (a scene
/// preset keeps them).
///
/// A palette file holds the same keys a scene file's material does (`gradientColours`,
/// `gradientPositions`, …), so it is read by `Material`'s own decoder and clamped the same way:
/// a missing key takes its default and nothing out of range gets through.
nonisolated struct SavedPalette: Equatable {
    var name: String
    /// A default material carrying the saved ramp. Only its palette settings mean anything.
    private(set) var material: Material

    init(name: String, from material: Material) {
        self.name = name
        self.material = Self.paletteOnly(material)
    }

    /// The active stops' colours, for a tile's checkmark and for Colors Only.
    var colours: [SIMD3<Double>] {
        Array(material.gradientColours.prefix(material.gradientCount))
    }

    var hasEmission: Bool {
        material.gradientEmissions.prefix(material.gradientCount).contains { $0 > 0 }
    }

    // MARK: Files

    static let fileFormat = "foldscape-palette"
    /// A palette file is a few hundred bytes; anything far bigger isn't one and is not read.
    static let largestFile = 64 * 1024

    enum FileError: Error, Equatable {
        case notAPalette
    }

    /// What the file holds: a marker that tells it from any other JSON, and the palette's keys.
    private struct File: Decodable {
        var format: String
        var palette: Material
    }

    private struct Keys: Encodable {
        var gradientColours: [SIMD3<Double>]
        var gradientCount: Int
        var gradientPositions: [Double]
        var gradientMidpoints: [Double]
        var gradientCurve: Material.GradientCurve
        var gradientEmissions: [Double]
        var gradientClamp: Bool
    }

    private struct FileToWrite: Encodable {
        var format: String
        var palette: Keys
    }

    func fileData() throws -> Data {
        let encoder = JSONEncoder()
        // Readable and stable, as scene files are (`SceneFile.data`).
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        // Only the stops in use: reading tops the lists up again (`Material.clamped`).
        let count = material.gradientCount
        let keys = Keys(
            gradientColours: Array(material.gradientColours.prefix(count)), gradientCount: count,
            gradientPositions: Array(material.gradientPositions.prefix(count)),
            gradientMidpoints: Array(material.gradientMidpoints.prefix(count)),
            gradientCurve: material.gradientCurve,
            gradientEmissions: Array(material.gradientEmissions.prefix(count)),
            gradientClamp: material.gradientClamp)
        return try encoder.encode(FileToWrite(format: Self.fileFormat, palette: keys))
    }

    init(name: String, fileData: Data) throws {
        guard fileData.count <= Self.largestFile else { throw FileError.notAPalette }
        let file = try JSONDecoder().decode(File.self, from: fileData)
        guard file.format == Self.fileFormat else { throw FileError.notAPalette }
        self.init(name: name, from: file.palette)
    }

    /// A clamped default material with `material`'s ramp and nothing else of it. The stops keep
    /// the Wrap or Clamp layout they were saved in, so evenly spaced ones can be told apart later.
    private static func paletteOnly(_ material: Material) -> Material {
        let source = material.clamped()
        var palette = Material()
        palette.gradientClamp = source.gradientClamp
        palette.takePalette(from: source)
        // The stops not in use are no part of the palette: whatever an earlier gradient left
        // there goes, so two palettes with the same stops are equal and a file holds no more.
        let unused = Material()
        for index in palette.gradientCount..<Material.gradientColourCount {
            palette.gradientColours[index] = unused.gradientColours[index]
            palette.gradientPositions[index] = 1
            palette.gradientMidpoints[index] = 0.5
            palette.gradientEmissions[index] = 0
        }
        return palette.clamped()
    }
}

nonisolated extension Material {
    /// Uses a saved palette as the gradient: its colours, stops, midpoints, curve and glow. Evenly
    /// spaced stops are spaced evenly for this material's own Wrap or Clamp mode, as when a
    /// built-in palette is applied. With `coloursOnly` (the Palette Library's Colors Only) it
    /// writes the colours and nothing else (`recolourGradient`).
    mutating func applySavedPalette(_ palette: SavedPalette, coloursOnly: Bool = false) {
        guard !coloursOnly else { return recolourGradient(palette.colours) }
        let before = clamped()
        var material = before
        material.takePalette(from: palette.material)
        // The colours past the palette's last stop keep theirs, for when the count goes up
        // again, as with a built-in palette (`applyGradient`).
        for index in material.gradientCount..<Self.gradientColourCount {
            material.gradientColours[index] = before.gradientColours[index]
        }
        self = material.clamped()
    }

    /// Whether this material's active gradient colours are `palette`'s.
    func matchesGradient(_ palette: SavedPalette) -> Bool {
        matchesGradient(colours: palette.colours)
    }
}
