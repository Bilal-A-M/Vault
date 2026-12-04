import SwiftUI

@main
struct VaultApp: App {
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
    }

    private var colorScheme: ColorScheme? {
        switch store.appearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}
