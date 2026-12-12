import SwiftUI

/// "Deleted Payday top-up · Undo", floating above the tab bar for five
/// seconds after an entry is deleted. Replaces the "Are you sure?" dialog:
/// deleting is one tap, and a slip costs one more.
struct UndoBar: View {
    @Environment(VaultStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let entry = store.recentlyDeleted {
            // Solid graphite, the inverse of the page: DESIGN.md rules out
            // frosted panels, and the bar must stay legible over any row.
            HStack(spacing: 12) {
                Text("Deleted \(name(entry))")
                    .font(.subheadline)
                    .foregroundStyle(VaultColor.onAccent)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button("Undo") { withAnimation(.snappy) { store.undoDelete() } }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(VaultColor.onAccent)
                    .underline()
                    .frame(minHeight: 44)
            }
            .padding(.leading, 18)
            .padding(.trailing, 14)
            .background(VaultColor.accent, in: Capsule())
            .padding(.horizontal, VaultSpace.page)
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            .task(id: entry.id) {
                AccessibilityNotification.Announcement("Deleted \(name(entry)). Undo available.").post()
                try? await Task.sleep(for: .seconds(5))
                if store.recentlyDeleted?.id == entry.id {
                    withAnimation(.snappy) { store.recentlyDeleted = nil }
                }
            }
        }
    }

    private func name(_ entry: Entry) -> String {
        if !entry.note.isEmpty { return entry.note }
        let amount = Money.format(cents: entry.amountCents, fraction: .auto)
        switch entry.kind {
        case .deposit: return "\(amount) deposit"
        case .withdrawal: return "\(amount) withdrawal"
        case .move: return "\(amount) move"
        }
    }
}
