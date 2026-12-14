import CloudKit
import CoreData
import Foundation

/// Real storage: the vault (people, goals, entries) in Core Data, and this
/// phone's preferences in UserDefaults.
///
/// With iCloud on (the "Vault iCloud" scheme, `CLOUDKIT_SYNC`), Core Data
/// mirrors the vault to CloudKit and the two phones share it:
/// - Whoever set the vault up owns it. It lives in their private database
///   (`Vault.sqlite`), and they invite their partner with a CKShare.
/// - The partner accepts the invite. The vault then appears in their shared
///   database (`Vault-shared.sqlite`), and their edits go straight into it.
///
/// Everything hangs off one root `Vault` record, so sharing that record shares
/// people, goals and entries together, and anything added later joins the
/// share through its `vault` relationship.
///
/// Without iCloud it is a plain local store with the same model, so turning
/// sync on later needs no migration.
final class CoreDataPersistence: VaultPersistence {
    enum Entity {
        static let vault = "Vault"
        static let person = "Person"
        static let goal = "Goal"
        static let entry = "Entry"
    }

    static let cloudKitContainerID = "iCloud.com.bilalmemon.vault"

    /// True only in the "Vault iCloud" build.
    #if CLOUDKIT_SYNC
    static let syncBuild = true
    #else
    static let syncBuild = false
    #endif

    let container: NSPersistentContainer
    let cloudKitEnabled: Bool
    let privateStore: NSPersistentStore
    private(set) var sharedStore: NSPersistentStore?
    var context: NSManagedObjectContext { container.viewContext }
    private let defaults: UserDefaults
    private static let preferencesKey = "vault.devicePreferences"

    /// What this phone last loaded or saved. Saves write only the difference
    /// from it, so an entry the partner added a moment ago is never deleted by
    /// a save made from an older copy of the vault.
    private var known = VaultSnapshot(people: [], goals: [], entries: [])
    private var hasLoaded = false

    private var changeHandler: (@MainActor () -> Void)?
    private var statusHandler: (@MainActor (SyncStatus) -> Void)?
    private var lastSuccessfulSync: Date?
    private var observers: [NSObjectProtocol] = []

    /// - Parameters:
    ///   - storeURL: the private store's file. Nil uses Application Support;
    ///     tests pass a temporary file. The shared store sits next to it.
    ///   - defaults: where this phone's preferences live.
    ///   - cloudKit: mirror to iCloud. On only in the iCloud build.
    init(storeURL: URL? = nil, defaults: UserDefaults = .standard, cloudKit: Bool = syncBuild) throws {
        self.defaults = defaults
        cloudKitEnabled = cloudKit
        container = cloudKit
            ? NSPersistentCloudKitContainer(name: "Vault", managedObjectModel: Self.model)
            : NSPersistentContainer(name: "Vault", managedObjectModel: Self.model)

        let privateURL = storeURL ?? Self.defaultStoreURL
        let folder = privateURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sharedURL = folder.appending(path: "Vault-shared.sqlite")

        var descriptions = [Self.description(url: privateURL, scope: cloudKit ? .private : nil)]
        if cloudKit { descriptions.append(Self.description(url: sharedURL, scope: .shared)) }
        container.persistentStoreDescriptions = descriptions

        var loadError: Error?
        container.loadPersistentStores { _, error in
            if let error { loadError = error }
        }
        if let loadError { throw loadError }

        let coordinator = container.persistentStoreCoordinator
        guard let privateStore = coordinator.persistentStore(for: privateURL) else {
            throw CocoaError(.persistentStoreOpen)
        }
        self.privateStore = privateStore
        if cloudKit { sharedStore = coordinator.persistentStore(for: sharedURL) }

        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        context.automaticallyMergesChangesFromParent = true
        context.transactionAuthor = "app"

        adoptOrphans()
        observeStores()
        #if DEBUG
        if cloudKit { Self.initializeSchemaOnce(container, defaults: defaults) }
        #endif
    }

    #if DEBUG
    /// Debug iCloud builds push every record type and field to the CloudKit
    /// *development* environment once, so the schema deployed to Production
    /// includes fields no real record has used yet (a move's goals, say).
    /// Bump the key when the model changes.
    private static func initializeSchemaOnce(_ container: NSPersistentContainer, defaults: UserDefaults) {
        let key = "vault.cloudKitSchemaInitialized.v2"
        CKContainer(identifier: cloudKitContainerID).accountStatus { status, error in
            NSLog("VAULT-CK account status %ld error %@", status.rawValue, String(describing: error))
        }
        guard !defaults.bool(forKey: key),
              let cloud = container as? NSPersistentCloudKitContainer else { return }
        // It talks to iCloud synchronously and can take a while: never on the
        // main thread, or iOS kills the app at launch.
        DispatchQueue.global(qos: .utility).async {
            do {
                try cloud.initializeCloudKitSchema(options: [])
                defaults.set(true, forKey: key)
                NSLog("VAULT-CK schema initialized in development")
            } catch {
                NSLog("VAULT-CK schema init failed: %@", String(describing: error))
            }
        }
    }
    #endif

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    static var defaultStoreURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Vault", directoryHint: .isDirectory)
            .appending(path: "Vault.sqlite")
    }

    private static func description(url: URL, scope: CKDatabase.Scope?) -> NSPersistentStoreDescription {
        let description = NSPersistentStoreDescription(url: url)
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        description.setOption(true as NSNumber, forKey: NSPersistentStoreRemoteChangeNotificationPostOptionKey)
        if let scope {
            let options = NSPersistentCloudKitContainerOptions(containerIdentifier: cloudKitContainerID)
            options.databaseScope = scope
            description.cloudKitContainerOptions = options
        }
        return description
    }

    // MARK: VaultPersistence

    func loadSnapshot() -> VaultSnapshot {
        hasLoaded = true
        guard let vault = activeVault() else {
            known = VaultSnapshot(people: [], goals: [], entries: [])
            return known
        }
        known = VaultSnapshot(
            people: fetch(Entity.person, in: vault, sortedBy: "order").compactMap(Self.person),
            goals: fetch(Entity.goal, in: vault, sortedBy: "order").compactMap(Self.goal),
            entries: fetch(Entity.entry, in: vault, sortedBy: "createdAt").compactMap(Self.entry)
        )
        return known
    }

    func loadPreferences() -> DevicePreferences {
        guard let data = defaults.data(forKey: Self.preferencesKey),
              let preferences = try? JSONDecoder().decode(DevicePreferences.self, from: data)
        else { return DevicePreferences(phoneOwnerID: nil, hasCompletedSetup: false) }
        return preferences
    }

    /// Writes what changed since this phone last loaded or saved: new and
    /// edited records are written, records removed here are deleted, and
    /// anything this phone never saw is left alone.
    func save(_ snapshot: VaultSnapshot) {
        if !hasLoaded { _ = loadSnapshot() }
        let vault = activeVault() ?? makeVault()

        apply(Entity.person, vault: vault,
              old: Self.rows(known.people, Self.values), new: Self.rows(snapshot.people, Self.values))
        apply(Entity.goal, vault: vault,
              old: Self.rows(known.goals, Self.values), new: Self.rows(snapshot.goals, Self.values))
        apply(Entity.entry, vault: vault,
              old: Self.rows(known.entries) { _, entry in Self.values(entry) },
              new: Self.rows(snapshot.entries) { _, entry in Self.values(entry) })
        known = snapshot

        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            // Keep the edit on screen. Forgetting what was saved makes the
            // next save write everything again (and delete nothing).
            context.rollback()
            known = VaultSnapshot(people: [], goals: [], entries: [])
            assertionFailure("Vault save failed: \(error)")
        }
    }

    func save(_ preferences: DevicePreferences) {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: Self.preferencesKey)
    }

    var initialStatus: SyncStatus { cloudKitEnabled ? .syncing : .localOnly }

    func observe(changes: @escaping @MainActor () -> Void, status: @escaping @MainActor (SyncStatus) -> Void) {
        changeHandler = changes
        statusHandler = status
    }

    var sharing: VaultSharing? { cloudKitEnabled ? self : nil }

    // MARK: The vault record

    /// The vault on screen. One shared with this phone wins over its own, so
    /// accepting the partner's invite switches to their vault. This phone's
    /// own vault (if setup ran before joining) is kept, not deleted.
    func activeVault() -> NSManagedObject? {
        let vaults = fetch(Entity.vault, sortedBy: "createdAt")
        if let sharedStore, let shared = vaults.first(where: { $0.objectID.persistentStore == sharedStore }) {
            return shared
        }
        return vaults.first
    }

    @discardableResult
    func makeVault() -> NSManagedObject {
        let vault = NSManagedObject(entity: Self.entity(Entity.vault), insertInto: context)
        context.assign(vault, to: privateStore)
        vault.setValue(UUID(), forKey: "id")
        vault.setValue(Date.now, forKey: "createdAt")
        return vault
    }

    /// Records saved before the vault record existed (the first, local-only
    /// build) are moved under one, so sharing takes them along.
    private func adoptOrphans() {
        let orphans = [Entity.person, Entity.goal, Entity.entry].flatMap { entity in
            let request = NSFetchRequest<NSManagedObject>(entityName: entity)
            request.predicate = NSPredicate(format: "vault == nil")
            request.affectedStores = [privateStore]
            return (try? context.fetch(request)) ?? []
        }
        guard !orphans.isEmpty else { return }
        let vault = fetch(Entity.vault, sortedBy: "createdAt").first { $0.objectID.persistentStore == privateStore }
            ?? makeVault()
        orphans.forEach { $0.setValue(vault, forKey: "vault") }
        try? context.save()
    }

    // MARK: Writing

    private typealias Row = [String: NSObject]

    private static func rows<T: Identifiable>(_ items: [T], _ values: (Int, T) -> Row) -> [UUID: Row] where T.ID == UUID {
        var rows: [UUID: Row] = [:]
        for (index, item) in items.enumerated() where rows[item.id] == nil {
            rows[item.id] = values(index, item)
        }
        return rows
    }

    private func apply(_ entity: String, vault: NSManagedObject, old: [UUID: Row], new: [UUID: Row]) {
        let removed = Set(old.keys).subtracting(new.keys)
        let changed = new.filter { id, values in old[id] != values }
        guard !removed.isEmpty || !changed.isEmpty else { return }

        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        request.predicate = NSPredicate(format: "id IN %@", Array(removed) + Array(changed.keys))
        var existing: [UUID: NSManagedObject] = [:]
        for object in (try? context.fetch(request)) ?? [] {
            guard let id = object.value(forKey: "id") as? UUID else { continue }
            if existing[id] == nil { existing[id] = object } else { context.delete(object) }
        }

        for id in removed { existing[id].map(context.delete) }
        // New records go in the vault's store: the owner's private database,
        // or the shared one on the partner's phone.
        let store = vault.objectID.isTemporaryID ? privateStore : (vault.objectID.persistentStore ?? privateStore)
        for (id, values) in changed {
            let object = existing[id] ?? {
                let new = NSManagedObject(entity: Self.entity(entity), insertInto: context)
                context.assign(new, to: store)
                new.setValue(id, forKey: "id")
                return new
            }()
            if object.value(forKey: "vault") as? NSManagedObject != vault {
                object.setValue(vault, forKey: "vault")
            }
            // Every key is written as a value or NSNull, so clearing a field
            // (a goal's date, say) is saved too.
            for (key, value) in values {
                let newValue: NSObject? = value is NSNull ? nil : value
                if object.value(forKey: key) as? NSObject != newValue { object.setValue(newValue, forKey: key) }
            }
        }
    }

    private static func values(_ index: Int, _ person: Person) -> Row {
        ["name": person.name as NSString, "color": person.color.rawValue as NSString, "order": index as NSNumber]
    }

    private static func values(_ index: Int, _ goal: Goal) -> Row {
        ["name": goal.name as NSString, "icon": goal.icon.rawValue as NSString,
         "targetCents": goal.targetCents as NSNumber, "targetDate": (goal.targetDate as NSDate?) ?? NSNull(),
         "createdAt": goal.createdAt as NSDate, "order": index as NSNumber]
    }

    private static func values(_ entry: Entry) -> Row {
        ["amountCents": entry.amountCents as NSNumber, "kind": entry.kind.rawValue as NSString,
         "date": entry.date as NSDate, "note": entry.note as NSString,
         "goalID": (entry.goalID as NSUUID?) ?? NSNull(), "toGoalID": (entry.toGoalID as NSUUID?) ?? NSNull(),
         "personID": entry.personID as NSUUID, "createdAt": entry.createdAt as NSDate]
    }

    func fetch(_ entity: String, in vault: NSManagedObject? = nil, sortedBy key: String?) -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
        if let vault { request.predicate = NSPredicate(format: "vault == %@", vault) }
        if let key { request.sortDescriptors = [NSSortDescriptor(key: key, ascending: true)] }
        return (try? context.fetch(request)) ?? []
    }

    // MARK: Reading

    private static func person(_ object: NSManagedObject) -> Person? {
        guard let id = object.value(forKey: "id") as? UUID else { return nil }
        return Person(id: id,
                      name: object.value(forKey: "name") as? String ?? "",
                      color: PersonColor(rawValue: object.value(forKey: "color") as? String ?? "") ?? .sky)
    }

    private static func goal(_ object: NSManagedObject) -> Goal? {
        guard let id = object.value(forKey: "id") as? UUID else { return nil }
        return Goal(id: id,
                    name: object.value(forKey: "name") as? String ?? "",
                    icon: GoalIcon(rawValue: object.value(forKey: "icon") as? String ?? "") ?? .star,
                    targetCents: (object.value(forKey: "targetCents") as? NSNumber)?.intValue ?? 0,
                    targetDate: object.value(forKey: "targetDate") as? Date,
                    createdAt: object.value(forKey: "createdAt") as? Date ?? .now)
    }

    private static func entry(_ object: NSManagedObject) -> Entry? {
        guard let id = object.value(forKey: "id") as? UUID,
              let personID = object.value(forKey: "personID") as? UUID,
              let kind = Entry.Kind(rawValue: object.value(forKey: "kind") as? String ?? "")
        else { return nil }
        let date = object.value(forKey: "date") as? Date ?? .now
        return Entry(id: id,
                     amountCents: (object.value(forKey: "amountCents") as? NSNumber)?.intValue ?? 0,
                     kind: kind,
                     date: date,
                     note: object.value(forKey: "note") as? String ?? "",
                     goalID: object.value(forKey: "goalID") as? UUID,
                     toGoalID: object.value(forKey: "toGoalID") as? UUID,
                     personID: personID,
                     createdAt: object.value(forKey: "createdAt") as? Date ?? date)
    }

    // MARK: Sync events

    private func observeStores() {
        guard cloudKitEnabled else { return }
        let center = NotificationCenter.default
        // The other phone's changes were imported: reload what's on screen.
        observers.append(center.addObserver(forName: .NSPersistentStoreRemoteChange,
                                            object: container.persistentStoreCoordinator, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.changeHandler?() }
        })
        observers.append(center.addObserver(forName: NSPersistentCloudKitContainer.eventChangedNotification,
                                            object: container, queue: .main) { [weak self] note in
            guard let self,
                  let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event
            else { return }
            let status = self.status(for: event)
            MainActor.assumeIsolated { self.statusHandler?(status) }
        })
    }

    /// One CloudKit event (setup, import or export) as a status line.
    func status(for event: NSPersistentCloudKitContainer.Event) -> SyncStatus {
        guard let end = event.endDate else { return .syncing }
        if event.succeeded {
            lastSuccessfulSync = end
            return .synced(end)
        }
        if let error = event.error, Self.isNoAccount(error) { return .notSignedIn }
        return .offline(lastSynced: lastSuccessfulSync ?? .distantPast)
    }

    /// Core Data reports "no iCloud account" as its own error (134400),
    /// CloudKit as `notAuthenticated`.
    static func isNoAccount(_ error: Error) -> Bool {
        let error = error as NSError
        if error.domain == NSCocoaErrorDomain, error.code == 134400 { return true }
        if (error as? CKError)?.code == .notAuthenticated { return true }
        if let underlying = error.userInfo[NSUnderlyingErrorKey] as? Error { return isNoAccount(underlying) }
        return false
    }

    // MARK: Model

    static func entity(_ name: String) -> NSEntityDescription { model.entitiesByName[name]! }

    /// Built once: Core Data warns if two models claim the same entities.
    /// CloudKit's rules: every attribute optional or defaulted, every
    /// relationship optional with an inverse, no unique constraints.
    static let model: NSManagedObjectModel = {
        func attribute(_ name: String, _ type: NSAttributeDescription.AttributeType,
                       default value: Any? = nil) -> NSAttributeDescription {
            let attribute = NSAttributeDescription()
            attribute.name = name
            attribute.type = type
            attribute.isOptional = true
            attribute.defaultValue = value
            return attribute
        }
        func entity(_ name: String, _ attributes: [NSAttributeDescription]) -> NSEntityDescription {
            let entity = NSEntityDescription()
            entity.name = name
            entity.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
            entity.properties = [attribute("id", .uuid)] + attributes
            return entity
        }

        let vault = entity(Entity.vault, [attribute("createdAt", .date)])
        let person = entity(Entity.person, [
            attribute("name", .string, default: ""),
            attribute("color", .string, default: PersonColor.sky.rawValue),
            attribute("order", .integer64, default: 0),
        ])
        let goal = entity(Entity.goal, [
            attribute("name", .string, default: ""),
            attribute("icon", .string, default: GoalIcon.star.rawValue),
            attribute("targetCents", .integer64, default: 0),
            attribute("targetDate", .date),
            attribute("createdAt", .date),
            attribute("order", .integer64, default: 0),
        ])
        let entry = entity(Entity.entry, [
            attribute("amountCents", .integer64, default: 0),
            attribute("kind", .string, default: Entry.Kind.deposit.rawValue),
            attribute("date", .date),
            attribute("note", .string, default: ""),
            attribute("goalID", .uuid),
            attribute("toGoalID", .uuid),
            attribute("personID", .uuid),
            attribute("createdAt", .date),
        ])

        // vault ⇄ people, goals, entries
        for (child, name) in [(person, "people"), (goal, "goals"), (entry, "entries")] {
            let toMany = NSRelationshipDescription()
            toMany.name = name
            toMany.destinationEntity = child
            toMany.minCount = 0
            toMany.maxCount = 0
            toMany.isOptional = true
            toMany.deleteRule = .cascadeDeleteRule

            let toOne = NSRelationshipDescription()
            toOne.name = "vault"
            toOne.destinationEntity = vault
            toOne.minCount = 0
            toOne.maxCount = 1
            toOne.isOptional = true
            toOne.deleteRule = .nullifyDeleteRule

            toMany.inverseRelationship = toOne
            toOne.inverseRelationship = toMany
            vault.properties.append(toMany)
            child.properties.append(toOne)
        }

        let model = NSManagedObjectModel()
        model.entities = [vault, person, goal, entry]
        return model
    }()
}
