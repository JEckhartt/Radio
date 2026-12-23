import SwiftUI

@main
struct RadioApp: App {
    @Environment(\.scenePhase) private var scenePhase
    private let services = Services.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(services.catalog)
                .environment(services.favorites)
                .environment(services.player)
                .task { await services.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await services.catalog.refreshIfStale() } }
                }
        }
    }
}
