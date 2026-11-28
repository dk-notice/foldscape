import Foundation

/// A scene saved as JSON: the format name, a version number, then the scene. Example:
///
///     { "format": "foldscape-scene", "version": 1,
///       "scene": { "camera": { … }, "fractal": { … } } }
///
/// The version only goes up for a change old code can't read safely. Adding a field doesn't
/// need one: a field missing from an older file keeps its default (each model struct's
/// `init(from:)`). Everything read is clamped (`SceneModel.clamped()`), so a hand-edited or
/// damaged file can't crash the renderer.
nonisolated enum SceneFile {
    static let format = "foldscape-scene"
    static let currentVersion = 1

    enum ReadError: LocalizedError, Equatable {
        case notAScene
        case newerVersion(Int)

        var errorDescription: String? {
            switch self {
            case .notAScene: "This isn't a Foldscape scene file."
            case .newerVersion(let version):
                "This scene was saved by a newer Foldscape (file version \(version)); this one reads up to version \(SceneFile.currentVersion)."
            }
        }
    }

    static func data(for scene: SceneModel) throws -> Data {
        let encoder = JSONEncoder()
        // Readable and stable, so files diff cleanly and are pleasant to edit by hand.
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(Envelope(format: format, version: currentVersion, scene: scene))
    }

    static func scene(from data: Data) throws -> SceneModel {
        let decoder = JSONDecoder()
        // Read the header on its own first, so a newer file gets the right message even if
        // its scene section no longer decodes.
        guard let header = try? decoder.decode(Header.self, from: data), header.format == format else {
            throw ReadError.notAScene
        }
        guard header.version <= currentVersion else { throw ReadError.newerVersion(header.version) }
        guard let envelope = try? decoder.decode(Envelope.self, from: data) else { throw ReadError.notAScene }
        return envelope.scene.clamped()
    }

    private struct Header: Decodable {
        var format: String
        var version: Int
    }

    private struct Envelope: Codable {
        var format: String
        var version: Int
        var scene: SceneModel
    }
}
