import Testing
@testable import Foldscape

extension SceneModel {
    /// A built-in preset's scene, by the name the Presets menu shows. Fails the test calling it
    /// when there is no such preset (one renamed or removed).
    static func builtInPreset(_ name: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> SceneModel {
        try #require(PresetLibrary.standard.builtInPresets().first { $0.name == name }, "no built-in preset \(name)",
                     sourceLocation: sourceLocation).scene
    }
}
