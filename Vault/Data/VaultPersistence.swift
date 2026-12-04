import Foundation

/// Where the vault is loaded from and saved to. The app only talks to this
/// protocol, so swapping mock data for Core Data + iCloud is one line in
/// `VaultApp`.
protocol VaultPersistence: AnyObject {
    func loadSnapshot() -> VaultSnapshot
    func loadPreferences() -> DevicePreferences
    func save(_ snapshot: VaultSnapshot)
    func save(_ preferences: DevicePreferences)

    /// Where sync stands before the first event arrives.
    var initialStatus: SyncStatus { get }
    /// Called on the main thread when another phone's changes arrive, and
    /// when sync status changes.
    func observe(changes: @escaping @MainActor () -> Void, status: @escaping @MainActor (SyncStatus) -> Void)
    /// Inviting and joining over iCloud; nil when this storage can't share.
    var sharing: VaultSharing? { get }
}

extension VaultPersistence {
    var initialStatus: SyncStatus { .localOnly }
    func observe(changes: @escaping @MainActor () -> Void, status: @escaping @MainActor (SyncStatus) -> Void) {}
    var sharing: VaultSharing? { nil }
}

/// Design-phase storage: keeps everything in memory, seeded from a mock
/// scenario. Changes last until the app is closed.
final class InMemoryPersistence: VaultPersistence {
    private var snapshot: VaultSnapshot
    private var preferences: DevicePreferences

    init(scenario: MockData.Scenario) {
        snapshot = MockData.snapshot(scenario)
        preferences = MockData.preferences(scenario)
    }

    func loadSnapshot() -> VaultSnapshot { snapshot }
    func loadPreferences() -> DevicePreferences { preferences }
    func save(_ snapshot: VaultSnapshot) { self.snapshot = snapshot }
    func save(_ preferences: DevicePreferences) { self.preferences = preferences }
}
