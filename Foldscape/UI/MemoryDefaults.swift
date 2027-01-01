import Foundation

/// Preferences kept in memory only, for a launch that must not touch the user's own: a
/// `--control` or benchmark launch (`AppState.forLaunch`), and every test.
///
/// Why not a suite with a throwaway name (`UserDefaults(suiteName:)`), as until 2027-01-01: a
/// suite is a file in `~/Library/Preferences`, and it can't be taken away again. Removing its
/// domain leaves a 42-byte file for good, and a file deleted at quit is written again by macOS's
/// preferences daemon a moment later (measured: deleted straight after the last change it was
/// back within 15 s, with or without a synchronize first). Over 18,000 such files had piled up,
/// about 70 from each full test run.
///
/// Only what the app and SwiftUI's `@AppStorage` use is overridden. A change is announced as
/// the real store announces one, to key-value observers and with `didChangeNotification`:
/// without the notification an `@AppStorage` whose key has a dot in it ("section.fractal")
/// didn't follow a change (`ControlRegisterViewTests` failed on a section that stayed shut).
nonisolated final class MemoryDefaults: UserDefaults, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Any] = [:]

    init() {
        // The app's own domain, never written: every read and write below stays in `values`.
        super.init(suiteName: nil)!
    }

    override func object(forKey defaultName: String) -> Any? {
        lock.withLock { values[defaultName] }
    }

    override func set(_ value: Any?, forKey defaultName: String) {
        willChangeValue(forKey: defaultName)
        lock.withLock { values[defaultName] = value }
        didChangeValue(forKey: defaultName)
        NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: self)
    }

    override func removeObject(forKey defaultName: String) { set(nil, forKey: defaultName) }
    override func value(forKey key: String) -> Any? { object(forKey: key) }
    override func setValue(_ value: Any?, forKey key: String) { set(value, forKey: key) }

    override func set(_ value: Int, forKey defaultName: String) { set(value as Any?, forKey: defaultName) }
    override func set(_ value: Float, forKey defaultName: String) { set(value as Any?, forKey: defaultName) }
    override func set(_ value: Double, forKey defaultName: String) { set(value as Any?, forKey: defaultName) }
    override func set(_ value: Bool, forKey defaultName: String) { set(value as Any?, forKey: defaultName) }
    override func set(_ url: URL?, forKey defaultName: String) { set(url as Any?, forKey: defaultName) }

    override func string(forKey defaultName: String) -> String? { object(forKey: defaultName) as? String }
    override func array(forKey defaultName: String) -> [Any]? { object(forKey: defaultName) as? [Any] }
    override func dictionary(forKey defaultName: String) -> [String: Any]? { object(forKey: defaultName) as? [String: Any] }
    override func data(forKey defaultName: String) -> Data? { object(forKey: defaultName) as? Data }
    override func stringArray(forKey defaultName: String) -> [String]? { object(forKey: defaultName) as? [String] }
    override func url(forKey defaultName: String) -> URL? { object(forKey: defaultName) as? URL }
    override func integer(forKey defaultName: String) -> Int { (object(forKey: defaultName) as? NSNumber)?.intValue ?? 0 }
    override func float(forKey defaultName: String) -> Float { (object(forKey: defaultName) as? NSNumber)?.floatValue ?? 0 }
    override func double(forKey defaultName: String) -> Double { (object(forKey: defaultName) as? NSNumber)?.doubleValue ?? 0 }
    override func bool(forKey defaultName: String) -> Bool { (object(forKey: defaultName) as? NSNumber)?.boolValue ?? false }

    override func dictionaryRepresentation() -> [String: Any] { lock.withLock { values } }
    /// Empties the store and touches no file.
    override func removePersistentDomain(forName domainName: String) { lock.withLock { values = [:] } }
    override func synchronize() -> Bool { true }
}
