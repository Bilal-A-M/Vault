import SwiftUI

/// After joining the partner's vault: the one setup question left.
struct PhoneOwnerSheet: View {
    @Environment(VaultStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Whose phone is this?").font(.largeTitle.bold())
                Text("You've joined the vault. Deposits you add here are logged as this person's.")
                    .foregroundStyle(VaultColor.textSecondary)
            }
            VStack(spacing: 12) {
                ForEach(store.people) { person in
                    Button { store.setPhoneOwner(person.id) } label: {
                        HStack(spacing: 14) {
                            PersonAvatar(person: person, size: 44, filled: true)
                            Text(person.name).font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(VaultColor.textTertiary)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .vaultCard(padding: 16)
                }
            }
            Spacer()
        }
        .foregroundStyle(VaultColor.textPrimary)
        .padding(.horizontal, VaultSpace.page)
        .padding(.top, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(VaultColor.background)
        .presentationDetents([.medium, .large])
    }
}

/// Covers the screen while an invite is opened.
struct JoiningOverlay: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView().controlSize(.large)
            Text("Opening your shared vault…")
                .font(.subheadline)
                .foregroundStyle(VaultColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(VaultColor.background)
        .accessibilityElement(children: .combine)
    }
}
