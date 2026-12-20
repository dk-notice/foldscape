import Foundation
import Testing
@testable import Foldscape

/// The built-in presets in `Foldscape/Presets/` must hold every setting. A setting missing from a
/// file takes its default when the file is read, so a later change to that default would quietly
/// change the preset's look. Each file must therefore be exactly what saving its own scene writes:
/// a new setting, or a value the file holds out of range, fails here until the files are written
/// out again (`writePresetsOut`, below).
///
/// Reads the files in the repository (not the app's copies), so the test and the rewrite see the
/// same files.
@Suite(.tags(.model))
struct BuiltInPresetTests {
    static let folder = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "Foldscape/Presets")

    static func presetFiles() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasSuffix(PresetLibrary.builtInSuffix) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Off while the presets are being written out, so it doesn't read them half-written.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WRITE_PRESETS"] == nil))
    func everyPresetStoresEverySetting() throws {
        let files = try Self.presetFiles()
        #expect(files.count > 10, "found the presets")
        for url in files {
            let stored = try Data(contentsOf: url)
            let written = try SceneFile.data(for: SceneFile.scene(from: stored))
            let differences = try Self.differences(stored, written)
            #expect(differences.isEmpty, """
                \(url.lastPathComponent) differs from its scene saved again at \
                \(differences.prefix(8).joined(separator: ", ")). If a setting was added on purpose, \
                write the presets out again: scripts/test.sh with TEST_RUNNER_WRITE_PRESETS=1 \
                (BuiltInPresetTests/writePresetsOut), then check the docs pictures are unchanged.
                """)
        }
    }

    /// Writes each preset out again as its scene saves today, keeping its look: the values are the
    /// ones the app already reads from the file (defaults for missing settings, clamped values).
    @Test(.enabled(if: ProcessInfo.processInfo.environment["WRITE_PRESETS"] != nil))
    func writePresetsOut() throws {
        for url in try Self.presetFiles() {
            let scene = try SceneFile.scene(from: Data(contentsOf: url))
            try SceneFile.data(for: scene).write(to: url, options: .atomic)
        }
    }

    /// The key paths where two JSON documents differ, e.g. `scene.glow` (missing on one side) or
    /// `scene.camera.yaw` (a different value).
    static func differences(_ a: Data, _ b: Data) throws -> [String] {
        func walk(_ a: Any?, _ b: Any?, _ path: String) -> [String] {
            if let a = a as? [String: Any], let b = b as? [String: Any] {
                return Set(a.keys).union(b.keys).sorted().flatMap {
                    walk(a[$0], b[$0], path.isEmpty ? $0 : "\(path).\($0)")
                }
            }
            if let a = a as? [Any], let b = b as? [Any], a.count == b.count {
                return zip(a, b).enumerated().flatMap { walk($1.0, $1.1, "\(path)[\($0)]") }
            }
            guard let a, let b else { return [path] }
            return (a as AnyObject).isEqual(b) ? [] : [path]
        }
        return walk(try JSONSerialization.jsonObject(with: a), try JSONSerialization.jsonObject(with: b), "")
    }
}
