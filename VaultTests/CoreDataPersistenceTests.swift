import CloudKit
import CoreData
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
        try CoreDataPersistence(storeURL: storeURL, defaults: defaults, cloudKit: false)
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

    // MARK: Two phones, one vault

    /// A save made from an older copy of the vault must not delete what the
    /// other phone added in the meantime, and both edits are kept.
    @Test func aStaleSaveKeepsTheOtherPhonesEntry() throws {
        try relaunch().save(MockData.snapshot(.populated))

        let mine = try relaunch()
        var myCopy = mine.loadSnapshot()

        let theirs = try relaunch()
        var theirCopy = theirs.loadSnapshot()
        let added = Entry(amountCents: 12_300, date: .now, note: "From the other phone",
                          personID: theirCopy.people[1].id, createdAt: .now)
        theirCopy.entries.append(added)
        theirs.save(theirCopy)

        // This phone hasn't seen it yet, and saves an edit of its own.
        myCopy.entries[0].note = "Edited here"
        mine.save(myCopy)

        let loaded = try relaunch().loadSnapshot()
        #expect(loaded.entries.contains(added))
        #expect(loaded.entries.first { $0.id == myCopy.entries[0].id }?.note == "Edited here")
        #expect(loaded.entries.count == myCopy.entries.count + 1)
    }

    /// Deleting on one phone removes only that entry, even if the other phone
    /// has added more since.
    @Test func aDeleteRemovesOnlyThatEntry() throws {
        try relaunch().save(MockData.snapshot(.populated))
        let mine = try relaunch()
        var myCopy = mine.loadSnapshot()

        let theirs = try relaunch()
        var theirCopy = theirs.loadSnapshot()
        let added = Entry(amountCents: 500, date: .now, personID: theirCopy.people[0].id, createdAt: .now)
        theirCopy.entries.append(added)
        theirs.save(theirCopy)

        let removed = myCopy.entries.removeFirst()
        mine.save(myCopy)

        let loaded = try relaunch().loadSnapshot()
        #expect(!loaded.entries.contains { $0.id == removed.id })
        #expect(loaded.entries.contains(added))
    }

    /// Sharing shares one record, so everything has to hang off it.
    @Test func everythingBelongsToOneVault() throws {
        let persistence = try relaunch()
        persistence.save(MockData.snapshot(.populated))

        let vaults = persistence.fetch(CoreDataPersistence.Entity.vault, sortedBy: nil)
        #expect(vaults.count == 1)
        for entity in [CoreDataPersistence.Entity.person, CoreDataPersistence.Entity.goal, CoreDataPersistence.Entity.entry] {
            let records = persistence.fetch(entity, sortedBy: nil)
            #expect(!records.isEmpty)
            #expect(records.allSatisfy { $0.value(forKey: "vault") as? NSObject == vaults.first })
        }
    }

    /// Without iCloud there's nothing to share, and the status says so.
    @Test func localBuildHasNoSharing() throws {
        let store = VaultStore(persistence: try relaunch())
        #expect(store.canShare == false)
        #expect(store.shareState == .notShared)
        #expect(store.syncStatus == .localOnly)
    }

    /// After joining, the people arrive but this phone doesn't know whose it
    /// is: the app asks, once.
    @Test func joiningAsksWhosePhoneThisIs() throws {
        let snapshot = MockData.snapshot(.populated)
        let persistence = try relaunch()
        persistence.save(snapshot)
        persistence.save(DevicePreferences(phoneOwnerID: nil, hasCompletedSetup: true))

        let store = VaultStore(persistence: try relaunch())
        #expect(store.needsPhoneOwner)
        store.setPhoneOwner(snapshot.people[1].id)
        #expect(!store.needsPhoneOwner)
        #expect(store.owner?.id == snapshot.people[1].id)
    }

    /// A vault saved by the first build (no vault record yet) opens in this
    /// one with nothing lost, and everything moved under one vault.
    @Test func aVaultFromTheFirstBuildMovesOver() throws {
        // The first build's model: the same records, no Vault, no relationships.
        let old = NSManagedObjectModel()
        old.entities = CoreDataPersistence.model.entities
            .filter { $0.name != CoreDataPersistence.Entity.vault }
            .map { entity in
                let copy = entity.copy() as! NSEntityDescription
                copy.properties = copy.properties.filter { $0 is NSAttributeDescription }
                return copy
            }
        let container = NSPersistentContainer(name: "Vault", managedObjectModel: old)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        container.persistentStoreDescriptions = [NSPersistentStoreDescription(url: storeURL)]
        container.persistentStoreDescriptions[0].setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        if let loadError { throw loadError }
        let person = NSManagedObject(entity: old.entitiesByName["Person"]!, insertInto: container.viewContext)
        let id = UUID()
        person.setValue(id, forKey: "id")
        person.setValue("Sam", forKey: "name")
        try container.viewContext.save()
        for store in container.persistentStoreCoordinator.persistentStores {
            try container.persistentStoreCoordinator.remove(store)
        }

        let persistence = try relaunch()
        #expect(persistence.loadSnapshot().people.map(\.id) == [id])
        #expect(persistence.fetch(CoreDataPersistence.Entity.vault, sortedBy: nil).count == 1)
    }

    /// "No iCloud account" arrives in two shapes; both read as not signed in.
    @Test func noICloudAccountIsRecognised() {
        #expect(CoreDataPersistence.isNoAccount(NSError(domain: NSCocoaErrorDomain, code: 134400)))
        #expect(CoreDataPersistence.isNoAccount(CKError(.notAuthenticated)))
        #expect(!CoreDataPersistence.isNoAccount(CKError(.networkUnavailable)))
    }
}
