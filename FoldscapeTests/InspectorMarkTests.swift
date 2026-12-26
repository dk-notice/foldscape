import Foundation
import Testing
@testable import Foldscape

/// The inspector's rows are tagged with what they show (step 38c, `SettingMark`), read from the
/// source as `InspectorHelpTests` does: a tag that names no saved value would never be marked,
/// and a saved value with no tagged row would change unseen. Rows are tagged by `.marked(…)`
/// and `mark:` (a vector's three rows, a light's number); section headings by `marks:`.
@Suite(.tags(.model))
struct InspectorMarkTests {
    /// Saved values with no inspector row: a fade a blend leaves part-way (`SettingName` says so),
    /// and the number of extra lights, whose picker has no row of its own (the Lights heading is
    /// marked instead).
    static let withoutARow: Set<String> = ["fog.amount", "ground.amount", "material.cutFace.amount", "lights"]

    @Test func everyTagNamesASavedValue() throws {
        let tags = try Self.tags()
        #expect(tags.rows.count > 50, "found the rows' tags")
        let wrong = try (tags.rows + tags.sections).filter { tag in
            let covers = try Self.covering(tag)
            return !SettingName.all.contains { covers($0.path) }
        }
        #expect(wrong.isEmpty, "tags that name no saved value (SettingName.all): \(wrong)")
    }

    @Test func everySavedValueHasATaggedRow() throws {
        let rows = try Self.tags().rows.map(Self.covering)
        let untagged = SettingName.all.map(\.path).filter { path in
            !Self.withoutARow.contains(path) && !rows.contains { covers in covers(path) }
        }
        #expect(untagged.isEmpty, "mark the inspector row of: \(untagged)")
    }

    /// A heading's ◀ ◆ ▶ step through its section's track (step 40b, `Track.Name.holding`), so
    /// each section's marks must all be in one track. A section mixing two would lose its arrows.
    @Test func everySectionBelongsToOneTrack() throws {
        let sections = try Self.tags().sectionGroups
        #expect(sections.count >= 15, "found the section headings")
        let mixed = sections.filter { Track.Name.holding($0) == nil }
        #expect(mixed.isEmpty, "sections whose marks name no single track: \(mixed)")
    }

    /// A section is shown on one tab, so every setting its heading marks must be on one tab
    /// too (`InspectorTab.showing`), or a tab's dot and a key's click would point at a tab
    /// without the row. Step 70a put the Shape and Surface tracks on two tabs each, by lists
    /// of names in `InspectorTab` that this holds against the headings.
    @Test func everySectionIsOnOneTab() throws {
        let sections = try Self.tags().sectionGroups
        let split = sections.filter { InspectorTab.showing(anyOf: Set($0)).count != 1 }
        #expect(split.isEmpty, "sections whose marks are on no tab or on several: \(split)")
    }

    // MARK: Reading the source

    /// Whether a path is what `tag` names or something it holds. In a tag, `#` stands for any
    /// one name or index (a light's number, a grade channel), as `#` does in `SettingName`'s
    /// paths. The pattern is built once for a tag: built again for every path, it was most of
    /// this suite's three seconds.
    static func covering(_ tag: String) throws -> (String) -> Bool {
        let pattern = NSRegularExpression.escapedPattern(for: tag).replacingOccurrences(of: "#", with: "[^.\\[\\]]+")
        let regex = try Regex("^" + pattern + "(?:[.\\[].*)?$")
        return { path in path.wholeMatch(of: regex) != nil }
    }

    /// The string literals after each tagging word in the section files, an interpolation
    /// written `#`: row tags and section tags apart, and each section heading's list. Read once
    /// for the three tests.
    static func tags() throws -> Tags { try read.get() }
    typealias Tags = (rows: [String], sections: [String], sectionGroups: [[String]])
    private static let read = Result { try readTags() }

    private static func readTags() throws -> Tags {
        let files = try FileManager.default.contentsOfDirectory(at: InspectorCheckboxTests.uiFolder,
                                                                includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Inspector+") && $0.pathExtension == "swift" }
        var rows: [String] = [], sections: [String] = [], sectionGroups: [[String]] = []
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for word in [".marked(", "mark: ", "marks: "] {
                var rest = text[...]
                while let found = rest.range(of: word) {
                    let (literals, end) = literalsOfOneArgument(text[found.upperBound...], opened: word.hasSuffix("("))
                    if word == "marks: " {
                        // (The transforms' `before ? […] : […]` reads as one list: both are Shape.)
                        sections += literals
                        sectionGroups.append(literals)
                    } else {
                        rows += literals
                    }
                    rest = text[end...]
                }
            }
        }
        return (rows, sections, sectionGroups)
    }

    /// The literals in one argument: up to the bracket that closes it (`opened`: the call's own
    /// parenthesis is already open), or a comma or the line's end outside brackets.
    private static func literalsOfOneArgument(_ text: Substring, opened: Bool) -> ([String], String.Index) {
        var literals: [String] = [], depth = opened ? 1 : 0
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if character == "\"" {
                let (literal, after) = literal(text[text.index(after: index)...])
                literals.append(literal)
                index = after
                continue
            }
            if "([".contains(character) { depth += 1 }
            if ")]".contains(character) {
                if depth == 0 { return (literals, index) }  // closes a bracket the argument is in
                depth -= 1
                if opened, depth == 0 { return (literals, index) }  // closes the call
            }
            if depth == 0, character == "," || character == "\n" || character == "{" { return (literals, index) }
            index = text.index(after: index)
        }
        return (literals, index)
    }

    /// A literal's text up to its closing quote, each `\(…)` written `#`, and where it ends.
    private static func literal(_ text: Substring) -> (String, String.Index) {
        var result = "", index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if character == "\"" { return (result, text.index(after: index)) }
            if character == "\\", text.index(after: index) < text.endIndex, text[text.index(after: index)] == "(" {
                var depth = 0
                while index < text.endIndex {
                    if text[index] == "(" { depth += 1 }
                    if text[index] == ")" { depth -= 1; if depth == 0 { break } }
                    index = text.index(after: index)
                }
                result.append("#")
            } else {
                result.append(character)
            }
            index = text.index(after: index)
        }
        return (result, index)
    }
}
