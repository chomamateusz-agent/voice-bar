import Foundation
import os

// UserDefaults is thread-safe but not Sendable; the lock also serializes read-modify-write updates.
public final class SettingsStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let lock = OSAllocatedUnfairLock()
    private static let key = "voicebar.settings"

    public init(defaults: UserDefaults = UserDefaults(suiteName: AppIdentity.appGroup)!) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        lock.withLock { loadUnlocked() }
    }

    public func save(_ settings: AppSettings) {
        lock.withLock { saveUnlocked(settings) }
    }

    public func update(_ mutate: (inout AppSettings) -> Void) {
        lock.withLockUnchecked {
            var settings = loadUnlocked()
            mutate(&settings)
            saveUnlocked(settings)
        }
    }

    private func loadUnlocked() -> AppSettings {
        guard let data = defaults.data(forKey: Self.key),
              let settings = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return settings
    }

    private func saveUnlocked(_ settings: AppSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
