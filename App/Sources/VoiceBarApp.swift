import Observation
import SwiftUI
import VoiceBarKit

enum AppRoute: Hashable {
    case home
    case history
    case settings
}

@MainActor
@Observable
final class AppRouter {
    var route: AppRoute = .home
}

@main
struct VoiceBarApp: App {
    @State private var coordinator = DictationCoordinator()
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(coordinator)
                .environment(router)
                .onOpenURL { url in
                    if let route = coordinator.handle(url: url) {
                        router.route = route
                    }
                }
        }
    }
}
