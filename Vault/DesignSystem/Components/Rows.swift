import SwiftUI

/// One deposit, withdrawal or move: avatar, title, "who · when · goal", amount.
struct ActivityRow: View {
    let entry: Entry
    let person: Person?
    /// The entry's goal; for a move, the goal it came from.
    let goal: Goal?
    /// For a move: the goal it went to.
    var toGoal: Goal? = nil
    var isNew = false
    /// e.g. "Vacation passed 75%" for a deposit that crossed a milestone.
    var effect: String? = nil
    var showGoal = true
    var ownerID: Person.ID? = nil
    /// On a goal's page, show a move as + or − for that goal.
    var goalContext: Goal.ID? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                // Accessibility text sizes: avatar and title on one line, then
                // the details and the amount underneath, each free to wrap.
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 12) {
                        if let person { PersonAvatar(person: person, size: 40) }
                        if isNew { NewTag() }
                        Spacer(minLength: 0)
                    }
                    Text(title).font(.body).foregroundStyle(VaultColor.textPrimary)
                    subtitle
                    amountText
                }
            } else {
                HStack(spacing: 12) {
                    if let person { PersonAvatar(person: person, size: 40) }
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(title).font(.body).foregroundStyle(VaultColor.textPrimary).lineLimit(1)
                            if isNew { NewTag() }
                        }
                        subtitle
                    }
                    Spacer(minLength: 8)
                    amountText
                }
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var amountText: some View {
        MoneyText(cents: amount, style: .row, signed: !entry.isMove || goalContext != nil)
            .foregroundStyle(VaultColor.textPrimary)
    }

    /// Signed for deposits, withdrawals and moves seen from one goal; a move
    /// in the overall history shows its plain amount (the total is unchanged).
    private var amount: Int {
        guard entry.isMove else { return entry.signedCents }
        if let goalContext { return entry.cents(for: goalContext) }
        return entry.amountCents
    }

    static func goalName(_ goal: Goal?) -> String { goal?.name ?? "Unassigned" }

    private var title: String {
        if !entry.note.isEmpty { return entry.note }
        if entry.isMove { return "Moved to \(Self.goalName(toGoal))" }
        if showGoal, let goal { return goal.name }
        return entry.kind.title
    }

    private var who: String {
        guard let person else { return "" }
        return person.id == ownerID ? "You" : person.name
    }

    @ViewBuilder private var subtitle: some View {
        let large = typeSize.isAccessibilitySize
        // A milestone gets its own line so neither it nor the details get cut off.
        let stacked = large || effect != nil
        (stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 4))) {
            Text(subtitleText)
                .lineLimit(large ? nil : 2)
            if let effect {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: "star.fill").font(.caption2).foregroundStyle(VaultColor.progress)
                    Text(effect).fontWeight(.semibold).foregroundStyle(VaultColor.progress).lineLimit(large ? nil : 2)
                }
            }
        }
        .font(.footnote)
        .foregroundStyle(VaultColor.textSecondary)
    }

    private var subtitleText: String {
        var parts = [who]
        if entry.isMove {
            // Without a note the title already names where it went
            // ("Moved to House deposit"); with a note, spell out the route.
            parts.append(entry.note.isEmpty ? "from \(Self.goalName(goal))"
                                            : "\(Self.goalName(goal)) → \(Self.goalName(toGoal))")
        } else if entry.isWithdrawal {
            parts.append(goal.map { "Withdrawal from \($0.name)" } ?? "Withdrawal")
        } else if showGoal, let goal, !entry.note.isEmpty {
            parts.append(goal.name)
        }
        parts.append(Self.day(entry.date))
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func day(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }
}

/// Section title with an optional "See all ›" link.
struct SectionTitle<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center) {
            Text(title).font(.title2.bold()).foregroundStyle(VaultColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
    }
}

extension SectionTitle where Trailing == EmptyView {
    init(_ title: String) { self.init(title: title) { EmptyView() } }
}

/// Icon in a circle, a title, a line of help, and an optional action.
struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(VaultColor.accent)
                .frame(width: 64, height: 64)
                .background(VaultColor.raised, in: Circle())
                .accessibilityHidden(true)
            Text(title).font(.title3.bold()).foregroundStyle(VaultColor.textPrimary)
            Text(message).font(.subheadline).foregroundStyle(VaultColor.textSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action).buttonStyle(.vaultPrimary).padding(.top, 6)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}
