import Foundation
import ImageIO

/// The scene inside a saved picture (PNG or HEIC), so File → Open on the picture brings back
/// the scene that made it. It's the same JSON as a scene file, stored as standard XMP metadata
/// (in a PNG that's an iTXt chunk) under Foldscape's own name, so other apps keep it and
/// ignore it.
nonisolated extension SceneFile {
    /// Kept when the bundle ID changed (release 1.3): every render made before carries it.
    static let xmpNamespace = "http://local.foldscape/1.0/"
    static let xmpPrefix = "foldscape"
    private static let xmpPath = "\(xmpPrefix):scene"

    /// Metadata holding `scene`, for `CGImageDestinationAddImageAndMetadata`.
    static func imageMetadata(for scene: SceneModel) throws -> CGImageMetadata {
        let json = String(decoding: try data(for: scene), as: UTF8.self)
        let metadata = CGImageMetadataCreateMutable()
        guard CGImageMetadataRegisterNamespaceForPrefix(metadata, xmpNamespace as CFString, xmpPrefix as CFString, nil),
              CGImageMetadataSetValueWithPath(metadata, nil, xmpPath as CFString, json as CFString)
        else { throw CocoaError(.fileWriteUnknown) }
        return metadata
    }

    /// The scene inside the picture at `url`, clamped; `ReadError.notAScene` if it has none.
    static func scene(fromImageAt url: URL) throws -> SceneModel {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let metadata = CGImageSourceCopyMetadataAtIndex(source, 0, nil),
              let json = CGImageMetadataCopyStringValueWithPath(metadata, nil, xmpPath as CFString) as String?
        else { throw ReadError.notAScene }
        return try scene(from: Data(json.utf8))
    }
}
