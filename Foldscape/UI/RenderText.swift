import Foundation

/// How the render dialogs and strips write times and sizes: "4 min left", "1.7 GB of memory".
enum RenderText {
    /// "40 s", "4 min", "1 h 20 min".
    static func duration(_ seconds: Double) -> String {
        if seconds < 60 { return "\(max(Int(seconds.rounded()), 1)) s" }
        let minutes = Int((seconds / 60).rounded())
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }

    /// "1.5 GB": memory and disk estimates, always in gigabytes with one decimal.
    static func gigabytes(_ bytes: Int64) -> String {
        (Double(bytes) / 1e9).formatted(.number.precision(.fractionLength(1))) + " GB"
    }

    /// What a render of another shape than the window's picture shows, or nil when the shapes
    /// match (to `ExportSizes.sameShapeTolerance`; a video's sides are made even, so an exact
    /// match would warn about a single pixel). The field of view is vertical, so only the sides
    /// differ.
    static func shapeNote(size: SIMD2<Int>, window: SIMD2<Int>) -> String? {
        let aspect = Double(size.x) / Double(max(size.y, 1))
        let windowAspect = Double(window.x) / Double(max(window.y, 1))
        guard !ExportSizes.isSameShape(aspect, windowAspect) else { return nil }
        return "A different shape from the window: the height shows the same, the sides show "
            + (aspect > windowAspect ? "more." : "less.")
    }

    /// "38 MB", "1.2 GB": a file's size, in Finder's units.
    static func fileSize(_ bytes: Int64) -> String { bytes.formatted(.byteCount(style: .file)) }
}
