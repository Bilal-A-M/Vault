import CloudKit
import SwiftUI

/// The single source of truth the screens read from. It holds the synced
/// vault (people, goals, entries) plus this phone's preferences, and derives
/// every total through `VaultMath`.
@MainActor
@Observable
final class VaultStore {

    // MARK: Synced data
    private(set) var people: [Person] = []
    private(set) var goals: [Goal] = []
    private(set) var entries: [Entry] = []

    // MARK: This phone
    private(set) var preferences = DevicePreferences(phoneOwnerID: nil, hasCompletedSetup: false)

    // MARK: Status
    /// The real vault's iCloud status (`localOnly` in builds without iCloud).
    /// Sample data (Debug builds) pretends to sync so its states can be previewed.
    var syncStatus: SyncStatus = .localOnly
    /// The real vault's status, kept while sample data is on screen.
    private var savedStatus: SyncStatus = .localOnly
    /// Whether the vault is shared with the partner's phone.
    private(set) var shareState: ShareState = .notShared
    /// An invite is being opened.
    private(set) var isJoining = false
    /// The invite is being prepared for the sharing sheet.
    private(set) var isPreparingShare = false
    /// Shown when inviting or joining fails.
    var sharingError: String?
    /// Set when the saved vault couldn't be opened; the app then runs on an
    /// empty, unsaved vault rather than risk overwriting the file.
    private(set) var storageFailed = false
    var isLoading = false

    /// Set when an entry crosses a milestone; the root view presents it.
    var celebration: Celebration?
    /// The sample data on screen, or nil for the real, saved vault.
    private(set) var scenario: MockData.Scenario?

    private var persistence: VaultPersistence
    /// The real store, kept while sample data is previewed so Debug can switch back.
    private var savedPersistence: VaultPersistence?

    /// Sample data in memory (previews, Debug).
    init(scenario: MockData.Scenario = .populated) {
        self.scenario = scenario
        persistence = InMemoryPersistence(scenario: scenario)
        syncStatus = .synced(.now)
        reload()
    }

    /// The real vault, saved on this phone (and in iCloud, in the iCloud build).
    init(persistence: VaultPersistence) {
        scenario = nil
        self.persistence = persistence
        savedPersistence = persistence
        syncStatus = persistence.initialStatus
        savedStatus = syncStatus
        reload()
        persistence.observe(
            changes: { [weak self] in
                guard let self, self.scenario == nil else { return }
                self.reload()
            },
            status: { [weak self] status in
                guard let self else { return }
                self.savedStatus = status
                if self.scenario == nil { self.syncStatus = status }
            })
        refreshShareState()
    }

    /// The vault couldn't be opened: run empty and unsaved, and say so.
    static func storageUnavailable() -> VaultStore {
        let store = VaultStore(scenario: .firstLaunch)
        store.scenario = nil
        store.syncStatus = .localOnly
        store.storageFailed = true
        return store
    }

    /// Debug: swap the whole vault for sample data, or (nil) back to the real one.
    func load(scenario: MockData.Scenario?) {
        if let scenario {
            self.scenario = scenario
            persistence = InMemoryPersistence(scenario: scenario)
            syncStatus = .synced(.now)
        } else if let savedPersistence {
            self.scenario = nil
            persistence = savedPersistence
            syncStatus = savedStatus
        }
        reload()
    }

    /// Debug: whether the real store is available to switch back to.
    var hasSavedVault: Bool { savedPersistence != nil }

    private func reload() {
        let snapshot = persistence.loadSnapshot()
        people = snapshot.people
        goals = snapshot.goals
        entries = snapshot.entries
        preferences = persistence.loadPreferences()
    }

    // MARK: Sharing

    /// Sharing is possible: the iCloud build, on the real vault.
    var canShare: Bool { scenario == nil && persistence.sharing != nil }

    func refreshShareState() {
        shareState = canShare ? persistence.sharing?.shareState() ?? .notShared : .notShared
    }

    /// Opens Apple's sharing sheet to invite the partner, or to see who has
    /// joined and stop sharing.
    func openSharing() async {
        guard canShare, !isPreparingShare, let sharing = persistence.sharing else { return }
        isPreparingShare = true
        defer { isPreparingShare = false }
        do {
            let (share, container) = try await sharing.prepareShare()
            SharingSheet.present(share: share, container: container, sharing: sharing) { [weak self] in
                self?.refreshShareState()
                self?.reload()
            }
        } catch {
            sharingError = Self.message(for: error)
        }
    }

    /// Opens the partner's invite. Their vault replaces whatever is on this
    /// phone (a vault set up here first is kept, just not shown), and setup is
    /// skipped: the only question left is whose phone this is.
    func acceptInvite(_ metadata: CKShare.Metadata) async {
        guard let sharing = savedPersistence?.sharing else { return }
        if scenario != nil { load(scenario: nil) }
        isJoining = true
        defer { isJoining = false }
        do {
            try await sharing.accept(metadata)
            preferences.hasCompletedSetup = true
            preferences.phoneOwnerID = nil
            preferences.lastSeen = .now
            persistence.save(preferences)
            reload()
            refreshShareState()
        } catch {
            sharingError = Self.message(for: error)
        }
    }

    /// Joined a vault and the people have arrived, but this phone doesn't
    /// know which of them it belongs to yet.
    var needsPhoneOwner: Bool {
        scenario == nil && hasCompletedSetup && people.count > 1
            && !people.contains { $0.id == preferences.phoneOwnerID }
    }

    private static func message(for error: Error) -> String {
        if CoreDataPersistence.isNoAccount(error) { return "Sign in to iCloud in the Settings app, then try again." }
        return switch (error as? CKError)?.code {
        case .networkUnavailable, .networkFailure: "Can't reach iCloud right now. Check your connection and try again."
        case .quotaExceeded: "Your iCloud storage is full."
        default: "Something went wrong with iCloud. Try again in a moment."
        }
    }

    private func persist() {
        persistence.save(VaultSnapshot(people: people, goals: goals, entries: entries))
        persistence.save(preferences)
    }

    // MARK: Preferences (bindable)

    var hideAmounts: Bool {
        get { preferences.hideAmounts }
        set { preferences.hideAmounts = newValue; persist() }
    }
    var depositAlerts: Bool {
        get { preferences.depositAlerts }
        set { preferences.depositAlerts = newValue; persist() }
    }
    var milestoneAlerts: Bool {
        get { preferences.milestoneAlerts }
        set { preferences.milestoneAlerts = newValue; persist() }
    }
    var appearance: Appearance {
        get { preferences.appearance }
        set { preferences.appearance = newValue; persist() }
    }
    var hasCompletedSetup: Bool { preferences.hasCompletedSetup }

    // MARK: People

    var owner: Person? { people.first { $0.id == preferences.phoneOwnerID } ?? people.first }
    var partner: Person? { people.first { $0.id != owner?.id } }

    func person(_ id: Person.ID) -> Person? { people.first { $0.id == id } }

    func setPhoneOwner(_ id: Person.ID) {
        preferences.phoneOwnerID = id
        persist()
    }

    func updatePerson(_ person: Person) {
        guard let index = people.firstIndex(where: { $0.id == person.id }) else { return }
        people[index] = person
        persist()
    }

    // MARK: Setup

    func completeSetup(people newPeople: [Person], ownerID: Person.ID) {
        people = newPeople
        preferences.phoneOwnerID = ownerID
        preferences.hasCompletedSetup = true
        preferences.lastSeen = .now
        persist()
    }

    /// Debug: show first-launch setup again.
    func replaySetup() { load(scenario: .firstLaunch) }

    /// Debug: delete the saved vault and start setup again.
    func eraseSavedVault() {
        guard let savedPersistence else { return }
        savedPersistence.save(VaultSnapshot(people: [], goals: [], entries: []))
        savedPersistence.save(DevicePreferences(phoneOwnerID: nil, hasCompletedSetup: false))
        load(scenario: nil)
    }

    // MARK: Goals

    func goal(_ id: Goal.ID?) -> Goal? {
        guard let id else { return nil }
        return goals.first { $0.id == id }
    }

    func saved(_ goal: Goal) -> Int { VaultMath.saved(goalID: goal.id, in: entries) }
    /// Savings not earmarked for any goal.
    var unassignedCents: Int { VaultMath.saved(goalID: nil, in: entries) }
    /// What a move can take from a goal (nil = savings not in any goal).
    func balance(_ goalID: Goal.ID?) -> Int { VaultMath.saved(goalID: goalID, in: entries) }
    func progress(_ goal: Goal) -> Double { VaultMath.progress(saved: saved(goal), target: goal.targetCents) }

    /// Goals ordered for display: in progress first (closest to done), then reached.
    var sortedGoals: [Goal] {
        goals.sorted { a, b in
            let pa = progress(a), pb = progress(b)
            if (pa >= 1) != (pb >= 1) { return pa < 1 }
            return pa > pb
        }
    }

    func saveGoal(_ goal: Goal) {
        if let index = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[index] = goal
        } else {
            goals.append(goal)
        }
        persist()
    }

    func deleteGoal(_ id: Goal.ID) {
        goals.removeAll { $0.id == id }
        // Entries stay in the vault total, just no longer assigned to a goal.
        for index in entries.indices {
            if entries[index].goalID == id { entries[index].goalID = nil }
            if entries[index].toGoalID == id { entries[index].toGoalID = nil }
        }
        // A move that now goes from "no goal" to "no goal" does nothing.
        entries.removeAll { $0.isMove && $0.goalID == $0.toGoalID }
        persist()
    }

    /// A milestone reached on this phone but not yet seen (drives the badge).
    func freshMilestone(for goal: Goal) -> Milestone? {
        Milestone.earned(at: progress(goal))
            .filter { !preferences.seenMilestones.contains(key(goal, $0)) }
            .max()
    }

    func markMilestonesSeen(for goal: Goal) {
        for milestone in Milestone.earned(at: progress(goal)) {
            preferences.seenMilestones.insert(key(goal, milestone))
        }
        persist()
    }

    private func key(_ goal: Goal, _ milestone: Milestone) -> String { "\(goal.id):\(milestone.rawValue)" }

    // MARK: Entries

    var totalCents: Int { VaultMath.total(entries) }
    var sortedEntries: [Entry] { entries.sorted { $0.date > $1.date } }

    func entry(_ id: Entry.ID) -> Entry? { entries.first { $0.id == id } }

    /// The partner logged it since this phone last looked.
    func isNew(_ entry: Entry) -> Bool {
        entry.personID != owner?.id && entry.createdAt > preferences.lastSeen
    }

    /// The milestone this entry pushed its goal past, if any.
    func milestoneCrossed(by entry: Entry) -> Milestone? {
        guard let goal = goal(entry.growingGoalID) else { return nil }
        let before = entries
            .filter { $0.touches(goal.id) && $0.id != entry.id && ($0.date, $0.createdAt) < (entry.date, entry.createdAt) }
            .reduce(0) { $0 + $1.cents(for: goal.id) }
        return VaultMath.crossedMilestones(before: before, after: before + entry.cents(for: goal.id),
                                           target: goal.targetCents).max()
    }

    /// Adds or updates an entry. Returns a celebration when a new deposit
    /// crosses a milestone, so the caller can present it after its sheet closes.
    @discardableResult
    func saveEntry(_ entry: Entry) -> Celebration? {
        var crossed: Milestone?
        if let goal = goal(entry.growingGoalID) {
            let before = saved(goal) - (self.entry(entry.id)?.cents(for: goal.id) ?? 0)
            crossed = VaultMath.crossedMilestones(before: before, after: before + entry.cents(for: goal.id),
                                                  target: goal.targetCents).max()
        }
        if let index = entries.firstIndex(where: { $0.id == entry.id }) {
            entries[index] = entry
        } else {
            entries.append(entry)
        }
        persist()
        guard let crossed, let goal = goal(entry.growingGoalID) else { return nil }
        return makeCelebration(goal: goal, milestone: crossed)
    }

    /// The last entry deleted, kept for a few seconds so it can be undone.
    var recentlyDeleted: Entry?

    func deleteEntry(_ id: Entry.ID) {
        recentlyDeleted = entry(id)
        entries.removeAll { $0.id == id }
        persist()
    }

    func undoDelete() {
        guard let entry = recentlyDeleted else { return }
        recentlyDeleted = nil
        if !entries.contains(where: { $0.id == entry.id }) { entries.append(entry) }
        persist()
    }

    func markSeen() {
        preferences.lastSeen = .now
        persist()
    }

    // MARK: Celebrations

    func makeCelebration(goal: Goal, milestone: Milestone) -> Celebration {
        let goalEntries = entries.filter { $0.touches(goal.id) }
        let months = Calendar.current.dateComponents([.month],
                                                     from: goalEntries.map(\.date).min() ?? goal.createdAt,
                                                     to: .now).month ?? 0
        return Celebration(goal: goal, milestone: milestone, savedCents: saved(goal),
                           shares: VaultMath.shares(goalEntries, people: people, goalID: goal.id), months: max(1, months))
    }

    func present(_ celebration: Celebration) {
        preferences.seenMilestones.insert(key(celebration.goal, celebration.milestone))
        persist()
        self.celebration = celebration
    }

    /// Debug: preview each celebration level on the first goal.
    func previewCelebration(_ milestone: Milestone) {
        guard let goal = sortedGoals.first ?? goals.first else { return }
        celebration = makeCelebration(goal: goal, milestone: milestone)
    }
}

struct Celebration: Identifiable {
    let id = UUID()
    let goal: Goal
    let milestone: Milestone
    let savedCents: Int
    let shares: [ContributionShare]
    let months: Int
}
