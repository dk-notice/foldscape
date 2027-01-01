import Foundation
import Testing
@testable import Foldscape

nonisolated extension SceneModel {
    /// A built-in preset's scene, by the name the Presets menu shows. Fails the test calling it
    /// when there is no such preset (one renamed or removed).
    static func builtInPreset(_ name: String, sourceLocation: SourceLocation = #_sourceLocation) throws -> SceneModel {
        try #require(PresetLibrary.standard.builtInPresets().first { $0.name == name }, "no built-in preset \(name)",
                     sourceLocation: sourceLocation).scene
    }

    /// The architectural folded-megastructure fixture (`foldsTwice`, `scale = 1`, `slab` base shape,
    /// `rotationStep`), loaded from the scene embedded in the gallery's `Mix halfway.foldscape` (read from the test bundle)
    /// with its original full-view camera distance so architectural tests and opt-in sheets keep
    /// working without shipping Megastructure as a built-in preset (step 51b).
    static func megastructureFixture() throws -> SceneModel {
        let url = try #require(Bundle(for: FixtureToken.self).url(forResource: "Mix halfway", withExtension: "foldscape"))
        var scene = try SceneFile.contents(from: Data(contentsOf: url)).scene
        scene.camera.distance = 48
        return scene
    }
}

private final class FixtureToken {}
