import SwiftUI

/// Move money between goals. Opened from the Goals tab and a goal's page,
/// never from the ＋ button. Shows exactly what each side loses and gains.
struct MoveSheet: View {
    let config: MoveSheetConfig
    @Environment(VaultStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var cents = 0
    @State private var fromID: Goal.ID?
    @State private var toID: Goal.ID?
    @State private var personID: Person.ID?
    @State private var date = Date.now
    @State private var note = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    private var large: Bool { typeSize.isAccessibilitySize }

    private var isEditing: Bool { config.editing != nil }

    /// A side's balance before this move (an edited move is taken out first).
    private func before(_ id: Goal.ID?) -> Int {
        store.balance(id) - (config.editing?.cents(for: id) ?? 0)
    }

    private var available: Int { max(0, before(fromID)) }

    private var problem: String? {
        if fromID == toID { return "Pick two different places." }
        if cents > available {
            return "\(ActivityRow.goalName(store.goal(fromID))) has \(Money.format(cents: available, fraction: .auto)) to move."
        }
        return nil
    }

    private var canSave: Bool { cents > 0 && personID != nil && problem == nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    amount
                    flow
                    if let problem, cents > 0 {
                        Label(problem, systemImage: "exclamationmark.circle")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(VaultColor.textPrimary)
                    }
                    details
                    Button(action: save) { Text(saveTitle) }
                        .buttonStyle(.vaultPrimary)
                        .disabled(!canSave)
                    if isEditing {
                        Button("Delete move", role: .destructive) {
                            if let entry = config.editing { store.deleteEntry(entry.id) }
                            dismiss()
                        }
                            .frame(minHeight: 44)
                    }
                }
                .padding(.horizontal, VaultSpace.page)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(VaultColor.background)
            .navigationTitle(isEditing ? "Edit move" : "Move money")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
    }

    // MARK: Amount

    private var amount: some View {
        VStack(spacing: 12) {
            Text("Amount to move").font(.subheadline).foregroundStyle(VaultColor.textSecondary)
            CurrencyField(cents: $cents, autofocus: !isEditing)
            ChipRow(alignment: .center) {
                ForEach([10_000, 50_000, 100_000], id: \.self) { step in
                    chip("+\(Money.format(cents: step, fraction: .never))") { cents += step }
                }
                chip("All") { cents = available }
                    .disabled(available == 0)
            }
        }
    }

    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14).frame(minHeight: 36)
            .background(VaultColor.raised, in: Capsule())
            .foregroundStyle(VaultColor.accent)
            .fixedSize()
    }

    // MARK: From → To

    private var flow: some View {
        VStack(spacing: 0) {
            side("From", selection: $fromID, delta: -cents)
            ZStack {
                Rectangle().fill(VaultColor.separator).frame(height: 1)
                Image(systemName: "arrow.down")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(VaultColor.textSecondary)
                    .frame(width: 32, height: 32)
                    .background(VaultColor.raised, in: Circle())
                    .overlay(Circle().strokeBorder(VaultColor.hairline))
            }
            .padding(.vertical, 4)
            .accessibilityHidden(true)
            side("To", selection: $toID, delta: cents)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(VaultColor.card, in: RoundedRectangle(cornerRadius: VaultRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VaultRadius.card, style: .continuous).strokeBorder(VaultColor.hairline))
    }

    /// One side of the move: which goal, what it loses or gains, and its
    /// balance and progress before → after.
    private func side(_ label: String, selection: Binding<Goal.ID?>, delta: Int) -> some View {
        let goal = store.goal(selection.wrappedValue)
        let was = before(selection.wrappedValue)
        let now = was + delta
        let grows = delta > 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                if let goal {
                    GoalRing(goal: goal, progress: VaultMath.progress(saved: now, target: goal.targetCents),
                             size: 44, lineWidth: 3.5)
                } else {
                    Image(systemName: "tray")
                        .font(.system(size: 16))
                        .foregroundStyle(VaultColor.textPrimary)
                        .frame(width: 44, height: 44)
                        .background(VaultColor.raised, in: Circle())
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.footnote).foregroundStyle(VaultColor.textSecondary)
                    goalMenu(selection: selection)
                }
                Spacer(minLength: 8)
                if delta != 0, !large { deltaText(delta) }
            }
            if delta != 0, large { deltaText(delta) }
            if delta == 0 {
                // Nothing typed yet: just what's there now, no "$4,680 → $4,680".
                HStack(spacing: 6) {
                    MoneyText(cents: max(0, was), style: .caption, fraction: .auto)
                    Text("saved")
                    if !large { Spacer() }
                    if let goal {
                        Text(VaultMath.percentText(VaultMath.progress(saved: was, target: goal.targetCents)))
                    } else {
                        Text("Not in a goal")
                    }
                }
                .font(.footnote)
                .foregroundStyle(VaultColor.textSecondary)
                .padding(.leading, large ? 0 : 56)
            } else {
                // At accessibility sizes the percentages go on their own line.
                (large ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))) {
                  HStack(spacing: 6) {
                    MoneyText(cents: was, style: .caption, fraction: .auto)
                    Image(systemName: "arrow.right").font(.caption2.weight(.semibold))
                    MoneyText(cents: now, style: .caption, fraction: .auto)
                        .foregroundStyle(VaultColor.textPrimary)
                  }
                    if !large { Spacer() }
                    if let goal {
                        let p0 = VaultMath.progress(saved: was, target: goal.targetCents)
                        let p1 = VaultMath.progress(saved: now, target: goal.targetCents)
                        let (a, b) = VaultMath.percentChange(from: p0, to: p1)
                        Text("\(a) → \(b)")
                            .foregroundStyle(grows && p1 > p0 ? VaultColor.progress : VaultColor.textSecondary)
                    } else {
                        Text("Not in a goal")
                    }
                }
                .font(.footnote)
                .foregroundStyle(VaultColor.textSecondary)
                .padding(.leading, large ? 0 : 56)
            }
        }
        .padding(.vertical, 12)
    }

    private func deltaText(_ delta: Int) -> some View {
        MoneyText(cents: delta, style: .title, fraction: .auto, signed: true)
            .foregroundStyle(delta > 0 ? VaultColor.progress : VaultColor.textPrimary)
            .accessibilityLabel(delta > 0 ? "Adds \(Money.format(cents: delta))" : "Takes \(Money.format(cents: -delta))")
    }

    private func goalMenu(selection: Binding<Goal.ID?>) -> some View {
        Menu {
            ForEach(store.sortedGoals) { goal in
                option(goal.name, id: goal.id, selection: selection)
            }
            option("Unassigned savings", id: nil, selection: selection)
        } label: {
            HStack(spacing: 4) {
                Text(selection.wrappedValue.flatMap { store.goal($0)?.name } ?? "Unassigned savings")
                    .font(.headline)
                    .foregroundStyle(VaultColor.textPrimary)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(VaultColor.textSecondary)
            }
        }
    }

    private func option(_ name: String, id: Goal.ID?, selection: Binding<Goal.ID?>) -> some View {
        Button {
            selection.wrappedValue = id
        } label: {
            let text = "\(name) · \(Money.format(cents: max(0, before(id)), fraction: .never))"
            if selection.wrappedValue == id { Label(text, systemImage: "checkmark") } else { Text(text) }
        }
    }

    // MARK: Who, when, note

    private var details: some View {
        VStack(spacing: 0) {
            DetailRow(label: "Moved by", minHeight: 52) {
                ChipRow(spacing: 6) {
                    ForEach(store.people) { person in
                        Button { personID = person.id } label: {
                            PersonChip(person: person, title: person.id == store.owner?.id ? "Me" : nil,
                                       selected: personID == person.id)
                                .fixedSize()
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Divider()
            DetailRow(label: "Date") {
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    .labelsHidden()
            }
            Divider()
            DetailRow(label: "Note") {
                TextField("Optional", text: $note)
                    .multilineTextAlignment(large ? .leading : .trailing)
                    .foregroundStyle(VaultColor.textSecondary)
            }
        }
        .font(.body)
        .foregroundStyle(VaultColor.textPrimary)
        .padding(.horizontal, 16)
        .background(VaultColor.raised, in: RoundedRectangle(cornerRadius: VaultRadius.list, style: .continuous))
    }

    private var saveTitle: String {
        if isEditing { return "Save changes" }
        guard cents > 0 else { return "Enter an amount" }
        return "Move \(Money.format(cents: cents, fraction: .auto)) to \(ActivityRow.goalName(store.goal(toID)))"
    }

    // MARK: Load / save

    private func load() {
        if let entry = config.editing {
            cents = entry.amountCents
            fromID = entry.goalID
            toID = entry.toGoalID
            personID = entry.personID
            date = entry.date
            note = entry.note
        } else {
            fromID = config.fromGoalID ?? store.sortedGoals.first(where: { store.saved($0) > 0 })?.id
            let others = store.sortedGoals.filter { $0.id != fromID }
            toID = (others.first { store.progress($0) < 1 } ?? others.first)?.id
            personID = store.owner?.id
        }
    }

    private func save() {
        guard let personID else { return }
        var entry = config.editing ?? Entry(amountCents: cents, kind: .move, date: date, personID: personID, createdAt: .now)
        entry.amountCents = cents
        entry.kind = .move
        entry.goalID = fromID
        entry.toGoalID = toID
        entry.personID = personID
        entry.date = date
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let celebration = store.saveEntry(entry)
        dismiss()
        if let celebration, !isEditing {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                store.present(celebration)
            }
        }
    }
}
