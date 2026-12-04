import Foundation

/// A deposit, withdrawal or move the couple logged. Vault never moves money
/// at the bank; it records what you already did. A move only re-earmarks
/// savings from one goal to another, so the vault total is unchanged.
struct Entry: Identifiable, Hashable, Codable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case deposit, withdrawal, move
        var id: String { rawValue }
        var title: String {
            switch self {
            case .deposit: "Deposit"
            case .withdrawal: "Withdrawal"
            case .move: "Move"
            }
        }
    }

    let id: UUID
    /// Always positive, in cents. Use `signedCents` for maths.
    var amountCents: Int
    var kind: Kind
    var date: Date
    var note: String
    /// The goal a deposit/withdrawal belongs to; for a move, the goal it comes
    /// from (nil = savings not in any goal).
    var goalID: Goal.ID?
    /// For a move only: the goal it goes to (nil = savings not in any goal).
    var toGoalID: Goal.ID?
    var personID: Person.ID
    /// When the entry was logged (drives "New" tags on the partner's phone).
    var createdAt: Date

    init(id: UUID = UUID(), amountCents: Int, kind: Kind = .deposit, date: Date,
         note: String = "", goalID: Goal.ID? = nil, toGoalID: Goal.ID? = nil,
         personID: Person.ID, createdAt: Date? = nil) {
        self.id = id
        self.amountCents = amountCents
        self.kind = kind
        self.date = date
        self.note = note
        self.goalID = goalID
        self.toGoalID = toGoalID
        self.personID = personID
        self.createdAt = createdAt ?? date
    }

    var isWithdrawal: Bool { kind == .withdrawal }
    var isMove: Bool { kind == .move }

    /// Effect on the vault total. A move changes no total, so it is 0.
    var signedCents: Int {
        switch kind {
        case .deposit: amountCents
        case .withdrawal: -amountCents
        case .move: 0
        }
    }

    /// Effect on one goal's balance (nil = savings not in any goal).
    func cents(for goalID: Goal.ID?) -> Int {
        switch kind {
        case .deposit, .withdrawal:
            return self.goalID == goalID ? signedCents : 0
        case .move:
            var cents = 0
            if self.goalID == goalID { cents -= amountCents }
            if toGoalID == goalID { cents += amountCents }
            return cents
        }
    }

    /// Whether this entry shows up on a goal's page.
    func touches(_ goalID: Goal.ID) -> Bool {
        self.goalID == goalID || (isMove && toGoalID == goalID)
    }

    /// The goal whose milestones this entry can push forward.
    var growingGoalID: Goal.ID? { isMove ? toGoalID : goalID }
}

/// One person's share of some total (split bars, contributor lists).
struct ContributionShare: Identifiable, Hashable {
    let person: Person
    let cents: Int
    var id: Person.ID { person.id }
}

/// What gets synced. Device-only preferences live in `DevicePreferences`.
struct VaultSnapshot: Codable, Hashable {
    var people: [Person]
    var goals: [Goal]
    var entries: [Entry]
}

/// Settings that belong to one phone and are never synced.
struct DevicePreferences: Codable, Hashable {
    var phoneOwnerID: Person.ID?
    var hasCompletedSetup: Bool
    var hideAmounts = false
    var depositAlerts = true
    var milestoneAlerts = true
    var appearance: Appearance = .system
    /// Entries the partner logged after this moment show a "New" tag.
    var lastSeen: Date = .now
    /// Milestones already celebrated on this phone ("goalID:percent").
    var seenMilestones: Set<String> = []
}

enum Appearance: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// iCloud sync status. `localOnly` in builds without iCloud (see the
/// "Vault iCloud" scheme); `offline` with `.distantPast` means never synced.
enum SyncStatus: Hashable {
    case localOnly
    case synced(Date)
    case syncing
    case offline(lastSynced: Date)
    /// No iCloud account on this phone, so nothing can sync.
    case notSignedIn
}
