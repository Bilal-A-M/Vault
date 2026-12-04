import Foundation
import Testing
@testable import Vault

/// Real storage: what's saved comes back after the app restarts.
@MainActor
struct CoreDataPersistenceTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    var storeURL: URL { folder.appending(path: "Vault.sqlite") }
    let defaults: UserDefaults = {
        let name = "vault.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }()

    /// A fresh persistence on the same file, like a relaunch.
    func relaunch() throws -> CoreDataPersistence {
        try CoreDataPersistence(storeURL: storeURL, defaults: defaults)
    }

    @Test func firstLaunchIsEmptyAndNotSetUp() throws {
        let persistence = try relaunch()
        #expect(persistence.loadSnapshot() == VaultSnapshot(people: [], goals: [], entries: []))
        #expect(persistence.loadPreferences().hasCompletedSetup == false)
    }

    @Test func wholeVaultSurvivesARelaunch() throws {
        let saved = MockData.snapshot(.populated)
        try relaunch().save(saved)

        let loaded = try relaunch().loadSnapshot()
        #expect(loaded.people == saved.people)          // order kept
        #expect(loaded.goals == saved.goals)            // order kept
        #expect(Set(loaded.entries) == Set(saved.entries))
    }

    @Test func editsAndDeletesAreSaved() throws {
        var snapshot = MockData.snapshot(.populated)
        try relaunch().save(snapshot)

        snapshot.goals[0].name = "Japan trip"
        snapshot.goals[0].targetDate = nil
        let removed = snapshot.entries.removeLast()
        snapshot.entries[0].note = "Edited"
        snapshot.entries[0].goalID = nil
        try relaunch().save(snapshot)

        let loaded = try relaunch().loadSnapshot()
        #expect(loaded.goals[0].name == "Japan trip")
        #expect(loaded.goals[0].targetDate == nil)
        #expect(!loaded.entries.contains { $0.id == removed.id })
        #expect(loaded.entries.first { $0.id == snapshot.entries[0].id } == snapshot.entries[0])
        #expect(loaded.entries.count == snapshot.entries.count)
    }

    @Test func preferencesSurviveARelaunch() throws {
        var preferences = DevicePreferences(phoneOwnerID: UUID(), hasCompletedSetup: true)
        preferences.hideAmounts = true
        preferences.appearance = .dark
        preferences.seenMilestones = ["a:50"]
        try relaunch().save(preferences)

        #expect(try relaunch().loadPreferences() == preferences)
    }

    @Test func setupAndADepositSurviveARelaunch() throws {
        let store = VaultStore(persistence: try relaunch())
        #expect(!store.hasCompletedSetup)

        let me = Person(name: "Sam", color: .sky)
        let partner = Person(name: "Alex", color: .rose)
        store.completeSetup(people: [me, partner], ownerID: me.id)
        store.saveEntry(Entry(amountCents: 12_550, date: .now, personID: me.id))

        let reopened = VaultStore(persistence: try relaunch())
        #expect(reopened.hasCompletedSetup)
        #expect(reopened.owner == me)
        #expect(reopened.entries.map(\.amountCents) == [12_550])
        #expect(reopened.syncStatus == .localOnly)
    }

    @Test func undoAfterDeleteIsSaved() throws {
        let store = VaultStore(persistence: try relaunch())
        let me = Person(name: "Sam", color: .sky)
        store.completeSetup(people: [me], ownerID: me.id)
        let entry = Entry(amountCents: 5_000, date: .now, personID: me.id)
        store.saveEntry(entry)

        store.deleteEntry(entry.id)
        #expect(try relaunch().loadSnapshot().entries.isEmpty)
        store.undoDelete()
        #expect(try relaunch().loadSnapshot().entries == [entry])
    }
}
