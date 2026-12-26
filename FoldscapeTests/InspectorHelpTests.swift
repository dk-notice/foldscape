import Foundation
import Testing

/// Every inspector row has a tooltip (steps 34c and 34c-2). The row functions (`Inspector.row`,
/// `numberRow`, `scrubField`, `xyzTiles`, `toggleRow`, `angleRow`, `postRow`), `SliderRow` and
/// `ScrubField` take the tooltip
/// as a required, non-optional argument, so the compiler holds most of it. What it can't hold,
/// this reads from the source, as `InspectorCheckboxTests` does: no `Inspector+…` section file
/// may build a bare `LabeledContent`, which would skip the tooltip.
@Suite(.tags(.model))
struct InspectorHelpTests {
    @Test func everyRowHasATooltip() throws {
        let files = try FileManager.default.contentsOfDirectory(at: InspectorCheckboxTests.uiFolder,
                                                                includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Inspector+") && $0.pathExtension == "swift" }
        #expect(files.count > 10, "found the inspector's section files")
        var missing: [String] = []
        for file in files {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
            for (index, line) in lines.enumerated() where line.contains("LabeledContent(") {
                missing.append("\(file.lastPathComponent):\(index + 1): \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
        #expect(missing.isEmpty, "rows without a tooltip (use row(_:help:) and give a help text):\n\(missing.joined(separator: "\n"))")
    }
}
