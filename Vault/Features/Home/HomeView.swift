import SwiftUI

struct HomeView: View {
    @Environment(VaultStore.self) private var store
    @Environment(AppRouter.self) private var router
    /// The goal under the dial's index mark; the Goals strip follows it.
    @State private var dialGoal: Goal.ID?

    var body: some View {
        @Bindable var store = store
        ScrollView {
            VStack(alignment: .leading, spacing: VaultSpace.group) {
                if store.isLoading {
                    HomeSkeleton()
                } else {
                    if case .offline = store.syncStatus { OfflineBanner(partner: store.partner?.name ?? "your partner") }
                    // The dial and this month's split are one group: the
                    // month sits right under the dial as its caption, unboxed.
                    VStack(spacing: 12) {
                        VaultDialCard(
                            totalCents: store.totalCents,
                            goals: store.sortedGoals.map { DialGoal(goal: $0, saved: store.saved($0)) },
                            isEmpty: store.entries.isEmpty,
                            onOpenGoal: { router.homePath.append(.goal($0)) },
                            onSelect: { dialGoal = $0 })
                        if store.entries.isEmpty {
                            Text("Tap ＋ to log your first deposit. It shows up here, on both your phones.")
                                .font(.subheadline).foregroundStyle(VaultColor.textSecondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 320)
                        } else {
                            MonthSummary()
                        }
                    }
                    .frame(maxWidth: .infinity)
                    GoalsStrip(focus: dialGoal)
                    if !store.entries.isEmpty { RecentActivity() }
                }
            }
            .padding(.horizontal, VaultSpace.page)
            .padding(.bottom, 24)
        }
        .background(VaultColor.background)
        .navigationTitle("Hi, \(store.owner?.name ?? "there")")
        .navigationSubtitle(store.isLoading ? "Opening the vault…"
                            : store.storageFailed ? "Not saving changes" : store.syncStatus.label)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink(value: Route.settings) {
                    AvatarPair(people: store.people)
                }
                .accessibilityLabel("People and settings")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    store.hideAmounts.toggle()
                } label: {
                    Image(systemName: store.hideAmounts ? "eye.slash" : "eye")
                }
                .accessibilityLabel(store.hideAmounts ? "Show balance" : "Hide balance")
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Route.settings) {
                    Image(systemName: "slider.horizontal.3")
                }
                .accessibilityLabel("Settings")
            }
        }
        .refreshable { await fakeSync() }
        .onDisappear { store.markSeen() }
    }

    /// Sample data only: pull-to-refresh pretends to sync. The real vault
    /// syncs on its own whenever iCloud has changes.
    private func fakeSync() async {
        guard store.scenario != nil else { return }
        store.syncStatus = .syncing
        try? await Task.sleep(for: .seconds(1))
        store.syncStatus = .synced(.now)
    }
}

private struct OfflineBanner: View {
    let partner: String
    @Environment(VaultStore.self) private var store

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "icloud.slash").font(.title3).foregroundStyle(VaultColor.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("Can't reach iCloud").font(.subheadline.weight(.semibold))
                Text("You're seeing what's on this phone. Deposits you add now will sync with \(partner) when you're back online.")
                    .font(.footnote).foregroundStyle(VaultColor.textSecondary)
            }
            Spacer(minLength: 0)
            // Sample data only: real sync retries by itself when iCloud is back.
            if store.scenario != nil {
                Button("Retry") { store.syncStatus = .synced(.now) }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .foregroundStyle(VaultColor.textPrimary)
        .vaultCard(padding: 14)
        .accessibilityElement(children: .combine)
    }
}

/// "December +$326" with the two-person split, set straight on the page
/// under the dial and kept to the dial's width so the two read as one object.
private struct MonthSummary: View {
    @Environment(VaultStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let month = VaultMath.entries(store.entries, inMonthOf: .now)
        let shares = VaultMath.shares(month, people: store.people)
        // At accessibility text sizes the rows stack, so nothing wraps mid-word.
        let large = typeSize.isAccessibilitySize
        let row = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        VStack(alignment: .leading, spacing: 14) {
            row {
                Text(Date.now.formatted(.dateTime.month(.wide))).font(.headline)
                if !large { Spacer() }
                MoneyText(cents: VaultMath.total(month), style: .row, fraction: .auto, signed: true)
            }
            .foregroundStyle(VaultColor.textPrimary)
            ContributionBar(shares: shares)
            row {
                ForEach(shares) { share in
                    HStack(spacing: 7) {
                        Circle().fill(share.person.color.solid).frame(width: 8, height: 8)
                        Text(share.person.name).foregroundStyle(VaultColor.textPrimary)
                        MoneyText(cents: share.cents, style: .row, fraction: .auto)
                            .foregroundStyle(VaultColor.textSecondary)
                    }
                    if !large && share.id != shares.last?.id { Spacer() }
                }
            }
            .font(.subheadline)
        }
        .frame(maxWidth: large ? .infinity : 320)
    }
}

private struct GoalsStrip: View {
    /// Set by the dial: scroll this goal's card into view.
    var focus: Goal.ID?
    @Environment(VaultStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var position: Goal.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Goals") {
                if !store.goals.isEmpty {
                    Button { router.tab = .goals } label: { ChevronLabel(title: "See all \(store.goals.count)") }
                }
            }
            if store.goals.isEmpty {
                Button { router.newGoal() } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "target").font(.title3).foregroundStyle(VaultColor.accent)
                            .frame(width: 48, height: 48).background(VaultColor.raised, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Create a goal").font(.headline).foregroundStyle(VaultColor.textPrimary)
                            Text("A vacation, a house, a rainy-day fund").font(.footnote).foregroundStyle(VaultColor.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(VaultColor.textTertiary)
                    }
                    .padding(18)
                    .overlay(RoundedRectangle(cornerRadius: VaultRadius.card, style: .continuous)
                        .strokeBorder(VaultColor.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                }
                .buttonStyle(.plain)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.sortedGoals) { goal in
                            NavigationLink(value: Route.goal(goal.id)) {
                                GoalCardCompact(goal: goal, saved: store.saved(goal), fresh: store.freshMilestone(for: goal))
                            }
                            .buttonStyle(.plain)
                            .id(goal.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, VaultSpace.page, for: .scrollContent)
                .scrollPosition(id: $position, anchor: .leading)
                .padding(.horizontal, -VaultSpace.page)
                .onChange(of: focus) { _, id in
                    let target = id ?? store.sortedGoals.first?.id
                    if reduceMotion { position = target } else { withAnimation(.snappy) { position = target } }
                }
            }
        }
    }
}

private struct RecentActivity: View {
    @Environment(VaultStore.self) private var store
    @Environment(AppRouter.self) private var router

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Recent activity") {
                Button { router.tab = .history } label: { ChevronLabel(title: "See all") }
            }
            VStack(spacing: 0) {
                let recent = Array(store.sortedEntries.prefix(4))
                ForEach(recent) { entry in
                    Button { router.edit(entry) } label: {
                        ActivityRow(entry: entry, person: store.person(entry.personID), goal: store.goal(entry.goalID),
                                    toGoal: store.goal(entry.toGoalID),
                                    isNew: store.isNew(entry),
                                    effect: store.milestoneCrossed(by: entry).flatMap { m in
                                        store.goal(entry.growingGoalID).map { "\($0.name) passed \(m.label)" }
                                    },
                                    ownerID: store.owner?.id)
                    }
                    .buttonStyle(.plain)
                    if entry.id != recent.last?.id { Divider().overlay(VaultColor.separator) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
            .background(VaultColor.card, in: RoundedRectangle(cornerRadius: VaultRadius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VaultRadius.card, style: .continuous).strokeBorder(VaultColor.hairline))
        }
    }
}

private struct HomeSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: VaultSpace.group) {
            // Same shapes as the loaded page: a round dial, then the month.
            VStack(spacing: 12) {
                SkeletonDial()
                    .frame(maxWidth: 320)
                    .padding(.top, 8)
                SkeletonBlock(height: 64, width: 320, radius: VaultRadius.list)
            }
            .frame(maxWidth: .infinity)
            HStack(spacing: 12) {
                SkeletonBlock(height: 150, width: 160, radius: VaultRadius.card)
                SkeletonBlock(height: 150, width: 160, radius: VaultRadius.card)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading your vault")
    }
}

#Preview("Home") {
    NavigationStack { HomeView().routes() }
        .environment(VaultStore())
        .environment(AppRouter())
        .preferredColorScheme(.dark)
}
