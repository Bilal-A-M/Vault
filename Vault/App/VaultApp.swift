import SwiftUI

@main
struct VaultApp: App {
    /// Receives iCloud invites (see `SceneDelegate`).
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    /// The real vault, saved on this phone. A first launch opens on setup.
    /// Sample data is only a Debug-menu switch away, never the default.
    @State private var store: VaultStore = {
        do {
            return VaultStore(persistence: try CoreDataPersistence())
        } catch {
            return .storageUnavailable()
        }
    }()
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(router)
                .onAppear {
                    ShareInbox.shared.setHandler { metadata in
                        Task { await store.acceptInvite(metadata) }
                    }
                }
        }
    }
}

/// Setup on first launch, then the tabbed app.
struct RootView: View {
    @Environment(VaultStore.self) private var store
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var store = store
        Group {
            if store.hasCompletedSetup {
                MainTabView()
            } else {
                OnboardingView()
            }
        }
        .environment(\.hideAmounts, store.hideAmounts)
        .preferredColorScheme(colorScheme)
        .tint(VaultColor.accent)
        .fullScreenCover(item: $store.celebration) { celebration in
            CelebrationView(celebration: celebration)
        }
        .sheet(isPresented: .constant(store.needsPhoneOwner)) {
            PhoneOwnerSheet()
                .interactiveDismissDisabled()
        }
        .overlay {
            if store.isJoining { JoiningOverlay() }
        }
        .alert("iCloud", isPresented: Binding(get: { store.sharingError != nil },
                                              set: { if !$0 { store.sharingError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.sharingError ?? "")
        }
    }

    private var colorScheme: ColorScheme? {
        switch store.appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
