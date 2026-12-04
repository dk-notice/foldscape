import Foundation
import Testing

/// Every inspector row outside the Shape tab has a tooltip (step 34c). The row functions
/// (`Inspector.row`, `numberRow`, `xyzRows`, `toggleRow`, `angleRow`, `postRow`) and `SliderRow`
/// take the tooltip as a required argument, so the compiler holds most of it. What it can't hold,
/// this reads from the source, as `InspectorCheckboxTests` does: a section file outside the
/// Shape tab may not pass `help: nil` or build a bare `LabeledContent`, which would skip the
/// tooltip. A new `Inspector+…` file is checked unless it is added to `shapeTab`.
struct InspectorHelpTests {
    /// The Shape tab's sections, whose tooltips wait for the shape review (step 37).
    static let shapeTab: Set = ["Inspector+Placement.swift", "Inspector+Fractal.swift", "Inspector+BaseShape.swift",
                                "Inspector+FoldPlanes.swift", "Inspector+Transforms.swift"]

    static func sectionFiles() throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: InspectorCheckboxTests.uiFolder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Inspector+") && $0.pathExtension == "swift" }
    }

    @Test func theShapeTabListNamesFilesThatExist() throws {
        let names = Set(try Self.sectionFiles().map(\.lastPathComponent))
        #expect(Self.shapeTab.subtracting(names).isEmpty, "renamed or removed: \(Self.shapeTab.subtracting(names))")
    }

    @Test func everyRowOutsideTheShapeTabHasATooltip() throws {
        let files = try Self.sectionFiles().filter { !Self.shapeTab.contains($0.lastPathComponent) }
        #expect(files.count > 5, "found the inspector's section files")
        var missing: [String] = []
        for file in files {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
            for (index, line) in lines.enumerated()
            where line.contains("LabeledContent(") || line.contains("help: nil") {
                missing.append("\(file.lastPathComponent):\(index + 1): \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
        #expect(missing.isEmpty, "rows without a tooltip (use row(_:help:) and give a help text):\n\(missing.joined(separator: "\n"))")
    }
}
