import CoreData
import Foundation

/// Real storage: the vault (people, goals, entries) in a Core Data store on
/// this phone, and this phone's preferences in UserDefaults.
///
/// The model is built in code and kept CloudKit-ready on purpose, so sharing
/// with the partner's phone can later switch this to
/// `NSPersistentCloudKitContainer` without a migration: every attribute is
/// optional or defaulted, there are no unique constraints, and records point
/// at each other by UUID instead of by relationship.
final class CoreDataPersistence: VaultPersistence {
    enum Entity {
        static let person = "Person"
        static let goal = "Goal"
        static let entry = "Entry"
    }

    private let container: NSPersistentContainer
    private var context: NSManagedObjectContext { container.viewContext }
    private let defaults: UserDefaults
    private static let preferencesKey = "vault.devicePreferences"

    /// - Parameters:
    ///   - storeURL: where the SQLite file lives. Nil uses Application Support;
    ///     tests pass a temporary file.
    ///   - defaults: where this phone's preferences live.
    init(storeURL: URL? = nil, defaults: UserDefaults = .standard) throws {
        self.defaults = defaults
        container = NSPersistentContainer(name: "Vault", managedObjectModel: Self.model)
        let url = storeURL ?? Self.defaultStoreURL
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let description = NSPersistentStoreDescription(url: url)
        description.shouldMigrateStoreAutomatically = true
        description.shouldInferMappingModelAutomatically = true
        // Turned on now so the CloudKit switch later sees every change.
        description.setOption(true as NSNumber, forKey: NSPersistentHistoryTrackingKey)
        container.persistentStoreDescriptions = [description]

        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        if let loadError { throw loadError }

        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        context.automaticallyMergesChangesFromParent = true
    }

    static var defaultStoreURL: URL {
        URL.applicationSupportDirectory
            .appending(path: "Vault", directoryHint: .isDirectory)
            .appending(path: "Vault.sqlite")
    }

    // MARK: VaultPersistence

    func loadSnapshot() -> VaultSnapshot {
        VaultSnapshot(
            people: fetch(Entity.person, sortedBy: "order").compactMap(Self.person),
            goals: fetch(Entity.goal, sortedBy: "order").compactMap(Self.goal),
            entries: fetch(Entity.entry, sortedBy: "createdAt").compactMap(Self.entry)
        )
    }

    func loadPreferences() -> DevicePreferences {
        guard let data = defaults.data(forKey: Self.preferencesKey),
              let preferences = try? JSONDecoder().decode(DevicePreferences.self, from: data)
        else { return DevicePreferences(phoneOwnerID: nil, hasCompletedSetup: false) }
        return preferences
    }

    /// Writes the whole vault: inserts what's new, updates what changed (and
    /// only what changed, so a later sync isn't flooded), deletes what's gone.
    func save(_ snapshot: VaultSnapshot) {
        sync(Entity.person, with: snapshot.people.enumerated().map { index, person in
            (person.id, ["name": person.name, "color": person.color.rawValue, "order": Int64(index)] as [String: Any?])
        })
        sync(Entity.goal, with: snapshot.goals.enumerated().map { index, goal in
            (goal.id, ["name": goal.name, "icon": goal.icon.rawValue, "targetCents": Int64(goal.targetCents),
                       "targetDate": goal.targetDate, "createdAt": goal.createdAt, "order": Int64(index)] as [String: Any?])
        })
        sync(Entity.entry, with: snapshot.entries.map { entry in
            (entry.id, ["amountCents": Int64(entry.amountCents), "kind": entry.kind.rawValue, "date": entry.date,
                        "note": entry.note, "goalID": entry.goalID, "toGoalID": entry.toGoalID,
                        "personID": entry.personID, "createdAt": entry.createdAt] as [String: Any?])
        })
        guard context.hasChanges else { return }
        do {
            try context.save()
        } catch {
            // Keep the in-memory edit on screen; the next save retries.
            context.rollback()
            assertionFailure("Vault save failed: \(error)")
        }
    }

    func save(_ preferences: DevicePreferences) {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: Self.preferencesKey)
    }

    // MARK: Writing

    private func sync(_ entity: String, with rows: [(UUID, [String: Any?])]) {
        var existing: [UUID: NSManagedObject] = [:]
        for object in fetch(entity, sortedBy: nil) {
            guard let id = object.value(forKey: "id") as? UUID else { continue }
            if existing[id] != nil {
                context.delete(object) // A duplicate record; keep one.
            } else {
                existing[id] = object
            }
        }
        for (id, values) in rows {
            let object = existing.removeValue(forKey: id)
                ?? {
                    let new = NSManagedObject(entity: Self.model.entitiesByName[entity]!, insertInto: context)
                    new.setValue(id, forKey: "id")
                    return new
                }()
            for (key, value) in values {
                let newValue = value.flatMap { $0 as? NSObject }
                let oldValue = object.value(forKey: key) as? NSObject
                if oldValue != newValue { object.setValue(newValue, forKey: key) }
            }
        }
        existing.values.forEach(context.delete)
    }

    private func fetch(_ entity: String, sortedBy key: String?) -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: entity)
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
                    targetCents: Int(object.value(forKey: "targetCents") as? Int64 ?? 0),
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
                     amountCents: Int(object.value(forKey: "amountCents") as? Int64 ?? 0),
                     kind: kind,
                     date: date,
                     note: object.value(forKey: "note") as? String ?? "",
                     goalID: object.value(forKey: "goalID") as? UUID,
                     toGoalID: object.value(forKey: "toGoalID") as? UUID,
                     personID: personID,
                     createdAt: object.value(forKey: "createdAt") as? Date ?? date)
    }

    // MARK: Model

    /// Built once: Core Data warns if two models claim the same entities.
    static let model: NSManagedObjectModel = {
        func attribute(_ name: String, _ type: NSAttributeDescription.AttributeType,
                       default value: Any? = nil) -> NSAttributeDescription {
            let attribute = NSAttributeDescription()
            attribute.name = name
            attribute.type = type
            attribute.isOptional = true   // CloudKit requires optional or defaulted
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

        let model = NSManagedObjectModel()
        model.entities = [
            entity(Entity.person, [
                attribute("name", .string, default: ""),
                attribute("color", .string, default: PersonColor.sky.rawValue),
                attribute("order", .integer64, default: 0),
            ]),
            entity(Entity.goal, [
                attribute("name", .string, default: ""),
                attribute("icon", .string, default: GoalIcon.star.rawValue),
                attribute("targetCents", .integer64, default: 0),
                attribute("targetDate", .date),
                attribute("createdAt", .date),
                attribute("order", .integer64, default: 0),
            ]),
            entity(Entity.entry, [
                attribute("amountCents", .integer64, default: 0),
                attribute("kind", .string, default: Entry.Kind.deposit.rawValue),
                attribute("date", .date),
                attribute("note", .string, default: ""),
                attribute("goalID", .uuid),
                attribute("toGoalID", .uuid),
                attribute("personID", .uuid),
                attribute("createdAt", .date),
            ]),
        ]
        return model
    }()
}
