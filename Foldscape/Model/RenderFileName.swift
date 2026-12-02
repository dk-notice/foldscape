import Foundation

/// The name a final render's save box suggests, as macOS names screenshots: "Megastructure
/// 2026-11-30 at 19.42.07", so repeated renders never ask "Replace?" (step 27a; after the owner's
/// gpucaster-mac). Videos keep the scene's name: choosing the same movie again resumes it.
nonisolated enum RenderFileName {
    /// `stem` is the scene file's name, or "Foldscape" before it's saved. Local time.
    static func stem(_ stem: String, at date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "\(stem) \(formatter.string(from: date))"
    }
}
