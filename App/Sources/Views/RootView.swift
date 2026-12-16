import SwiftUI
import VoiceBarKit

@MainActor
struct RootView: View {
    @Environment(DictationCoordinator.self) private var coordinator
    @Environment(AppRouter.self) private var router
    @Environment(\.scenePhase) private var scenePhase
    @State private var settings = AppSettings()

    var body: some View {
        @Bindable var router = router

        Group {
            if settings.onboardingCompleted {
                TabView(selection: $router.route) {
                    NavigationStack {
                        HomeView(settings: settings)
                    }
                    .tabItem { Label("Dyktowanie", systemImage: "mic") }
                    .tag(AppRoute.home)

                    NavigationStack {
                        HistoryView()
                    }
                    .tabItem { Label("Historia", systemImage: "clock") }
                    .tag(AppRoute.history)

                    NavigationStack {
                        SettingsView(settings: $settings)
                    }
                    .tabItem { Label("Ustawienia", systemImage: "gearshape") }
                    .tag(AppRoute.settings)
                }
            } else {
                NavigationStack {
                    OnboardingView(settings: $settings)
                }
            }
        }
        .onAppear(perform: reloadSettings)
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            reloadSettings()
            coordinator.appDidBecomeActive()
        }
    }

    private func reloadSettings() {
        settings = coordinator.settingsStore.load()
    }
}
