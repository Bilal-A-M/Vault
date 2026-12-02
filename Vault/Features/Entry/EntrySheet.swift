import SwiftUI

/// Add deposit, Log withdrawal, Move money, and Edit, in one sheet.
struct EntrySheet: View {
    let config: EntrySheetConfig
    @Environment(VaultStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var kind: Entry.Kind = .deposit
    @State private var cents = 0
    /// The goal (deposit/withdrawal) or the goal it comes from (move).
    @State private var goalID: Goal.ID?
    /// Move only: the goal it goes to.
    @State private var toGoalID: Goal.ID?
    @State private var personID: Person.ID?
    @State private var date = Date.now
    @State private var note = ""
    @State private var confirmDelete = false

    private var isEditing: Bool { config.editing != nil }
    private var goal: Goal? { store.goal(goalID) }
    private var toGoal: Goal? { store.goal(toGoalID) }

    /// What the source of a move holds, not counting this entry if editing.
    private var available: Int {
        store.balance(goalID) - (config.editing?.cents(for: goalID) ?? 0)
    }

    private var moveProblem: String? {
        guard kind == .move else { return nil }
        if goalID == toGoalID { return "Pick two different places." }
        if cents > available {
            return "\(ActivityRow.goalName(goal)) has \(Money.format(cents: max(available, 0), fraction: .auto)) to move."
        }
        return nil
    }

    private var canSave: Bool { cents > 0 && personID != nil && moveProblem == nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Picker("Type", selection: $kind) {
                        ForEach(Entry.Kind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    VStack(spacing: 12) {
                        Text("Amount").font(.subheadline).foregroundStyle(VaultColor.textSecondary)
                        CurrencyField(cents: $cents, autofocus: !isEditing, negative: kind == .withdrawal)
                        HStack(spacing: 8) {
                            ForEach([5_000, 10_000, 50_000], id: \.self) { step in
                                Button("\(kind == .withdrawal ? "−" : "+")\(Money.format(cents: step, fraction: .never))") { cents += step }
                                    .font(.subheadline.weight(.medium))
                                    .padding(.horizontal, 14).frame(minHeight: 36)
                                    .background(VaultColor.raised, in: Capsule())
                                    .foregroundStyle(VaultColor.accent)
                            }
                        }
                    }
                    .padding(.top, 4)

                    details

                    if let moveProblem, cents > 0 {
                        Label(moveProblem, systemImage: "exclamationmark.circle")
                            .font(.footnote.weight(.semibold)).foregroundStyle(VaultColor.textPrimary)
                    } else if let preview {
                        Text(preview).font(.footnote).foregroundStyle(VaultColor.textSecondary)
                            .multilineTextAlignment(.center)
                    }

                    Button(action: save) { Text(saveTitle) }
                        .buttonStyle(.vaultPrimary)
                        .disabled(!canSave)

                    if isEditing {
                        Button("Delete entry", role: .destructive) { confirmDelete = true }
                            .frame(minHeight: 44)
                    }
                }
                .padding(.horizontal, VaultSpace.page)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(VaultColor.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .confirmationDialog("Delete this entry?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let entry = config.editing { store.deleteEntry(entry.id) }
                    dismiss()
                }
            } message: {
                Text("It will be removed from both phones.")
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
        .onChange(of: kind) { _, newKind in
            // Switching to Move: start from somewhere with money, go somewhere else.
            guard newKind == .move, toGoalID == nil || toGoalID == goalID else { return }
            toGoalID = defaultDestination(from: goalID)
        }
    }

    private var details: some View {
        VStack(spacing: 0) {
            if kind == .move {
                goalRow("From", selection: $goalID, none: "Unassigned savings")
                Divider()
                goalRow("To", selection: $toGoalID, none: "Unassigned savings")
            } else {
                goalRow("Goal", selection: $goalID, none: "No goal")
            }
            Divider()
            HStack {
                Text(byLabel)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(store.people) { person in
                        Button { personID = person.id } label: {
                            PersonChip(person: person, title: person.id == store.owner?.id ? "Me" : nil,
                                       selected: personID == person.id)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(minHeight: 52)
            Divider()
            DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                .frame(minHeight: 48)
            Divider()
            HStack {
                Text("Note")
                TextField("Optional", text: $note)
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(VaultColor.textSecondary)
            }
            .frame(minHeight: 48)
        }
        .font(.body)
        .foregroundStyle(VaultColor.textPrimary)
        .padding(.horizontal, 16)
        .background(VaultColor.raised, in: RoundedRectangle(cornerRadius: VaultRadius.list, style: .continuous))
    }

    private func goalRow(_ label: String, selection: Binding<Goal.ID?>, none: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Picker(label, selection: selection) {
                Text(none).tag(Goal.ID?.none)
                ForEach(store.sortedGoals) { Text($0.name).tag(Goal.ID?.some($0.id)) }
            }
            .labelsHidden()
            .tint(VaultColor.textSecondary)
        }
        .frame(minHeight: 48)
    }

    private var byLabel: String {
        switch kind {
        case .deposit: "Added by"
        case .withdrawal: "Taken by"
        case .move: "Moved by"
        }
    }

    private var title: String {
        switch (kind, isEditing) {
        case (.deposit, false): "Add deposit"
        case (.withdrawal, false): "Log withdrawal"
        case (.move, false): "Move money"
        case (.deposit, true): "Edit deposit"
        case (.withdrawal, true): "Edit withdrawal"
        case (.move, true): "Edit move"
        }
    }

    private var saveTitle: String {
        let amount = Money.format(cents: cents, fraction: .auto)
        if isEditing { return "Save changes" }
        switch (kind, goal) {
        case (.deposit, .some(let goal)): return "Add \(amount) to \(goal.name)"
        case (.deposit, .none): return "Add \(amount)"
        case (.withdrawal, .some(let goal)): return "Log \(amount) withdrawal from \(goal.name)"
        case (.withdrawal, .none): return "Log \(amount) withdrawal"
        case (.move, _): return "Move \(amount) to \(ActivityRow.goalName(toGoal))"
        }
    }

    /// "Vacation goes from 78% to 81%"; for a move, both goals.
    private var preview: String? {
        guard cents > 0 else { return nil }
        if kind == .move {
            let lines = [change(goal, by: -cents), change(toGoal, by: cents)].compactMap { $0 }
            return lines.isEmpty ? nil : lines.joined(separator: "\n")
        }
        return change(goal, by: kind == .deposit ? cents : -cents)
    }

    private func change(_ goal: Goal?, by delta: Int) -> String? {
        guard let goal else { return nil }
        let current = store.saved(goal) - (config.editing?.cents(for: goal.id) ?? 0)
        let from = VaultMath.progress(saved: current, target: goal.targetCents)
        let to = VaultMath.progress(saved: current + delta, target: goal.targetCents)
        return "\(goal.name) goes from \(Self.percent(from)) to \(Self.percent(to))"
    }

    /// The first goal still in progress that isn't the source.
    private func defaultDestination(from source: Goal.ID?) -> Goal.ID? {
        let others = store.sortedGoals.filter { $0.id != source }
        return (others.first { store.progress($0) < 1 } ?? others.first)?.id
    }

    static func percent(_ value: Double) -> String {
        let pct = value * 100
        return pct.rounded() == pct ? "\(Int(pct))%" : String(format: "%.1f%%", pct)
    }

    private func load() {
        if let entry = config.editing {
            kind = entry.kind
            cents = entry.amountCents
            goalID = entry.goalID
            toGoalID = entry.toGoalID
            personID = entry.personID
            date = entry.date
            note = entry.note
        } else {
            kind = config.kind
            if config.kind == .move {
                goalID = config.goalID ?? store.sortedGoals.first(where: { store.saved($0) > 0 })?.id
                toGoalID = config.toGoalID ?? defaultDestination(from: goalID)
            } else {
                goalID = config.goalID ?? store.sortedGoals.first(where: { store.progress($0) < 1 })?.id
            }
            personID = store.owner?.id
        }
    }

    private func save() {
        guard let personID else { return }
        var entry = config.editing ?? Entry(amountCents: cents, date: date, personID: personID, createdAt: .now)
        entry.amountCents = cents
        entry.kind = kind
        entry.goalID = goalID
        entry.toGoalID = kind == .move ? toGoalID : nil
        entry.personID = personID
        entry.date = date
        entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let celebration = isEditing ? nil : store.saveEntry(entry)
        if isEditing { store.saveEntry(entry) }
        dismiss()
        if let celebration {
            // Let the sheet finish closing before the celebration covers the screen.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                store.present(celebration)
            }
        }
    }
}
