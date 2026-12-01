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

    /// "38 MB", "1.2 GB": a file's size, in Finder's units.
    static func fileSize(_ bytes: Int64) -> String { bytes.formatted(.byteCount(style: .file)) }
}
