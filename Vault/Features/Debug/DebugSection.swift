import SwiftUI

/// Settings → Preview & debug: jump to any state without clicking through.
struct DebugSection: View {
    @Environment(VaultStore.self) private var store
    @State private var confirmErase = false

    var body: some View {
        @Bindable var store = store
        Section {
            Picker("Data", selection: Binding(get: { store.scenario }, set: { store.load(scenario: $0) })) {
                if store.hasSavedVault { Text("Your saved vault").tag(MockData.Scenario?.none) }
                ForEach(MockData.Scenario.allCases) { Text("Sample: \($0.title)").tag(MockData.Scenario?.some($0)) }
            }
            Picker("Sync state", selection: Binding(
                get: { if case .offline = store.syncStatus { return 1 } else { return 0 } },
                set: { store.syncStatus = $0 == 1 ? .offline(lastSynced: .now.addingTimeInterval(-7200)) : .synced(.now) })) {
                Text("Synced").tag(0)
                Text("Can't sync").tag(1)
            }
            Toggle("Show loading state", isOn: $store.isLoading)
            ForEach(Milestone.allCases) { milestone in
                Button("Show \(milestone.label) celebration") { store.previewCelebration(milestone) }
                    .foregroundStyle(VaultColor.textPrimary)
                    .disabled(store.goals.isEmpty)
            }
            NavigationLink("Notification permission prompt", value: Route.notificationPermission)
            NavigationLink("Design system gallery", value: Route.gallery)
            Button("Replay first-launch setup (sample)", role: .destructive) { store.replaySetup() }
            if store.hasSavedVault {
                Button("Erase saved vault", role: .destructive) { confirmErase = true }
            }
        } header: {
            Text("Preview & debug")
        } footer: {
            Text("Sample data lives in memory and resets when the app closes. Your saved vault isn't touched unless you erase it.")
        }
        .confirmationDialog("Erase the saved vault?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Erase", role: .destructive) { store.eraseSavedVault() }
        } message: {
            Text("People, goals and every entry on this phone are deleted, and setup starts again. This can't be undone.")
        }
    }
}
