import Foundation
import RadioCore

/// Gedeeld tussen het telefoonscherm en CarPlay: die kunnen los van elkaar opstarten.
@MainActor
final class Services {
    static let shared = Services()

    let catalog = CatalogStore()
    let favorites = FavoritesStore()
    let player = RadioPlayer()

    private init() {}

    func start() async {
        await catalog.load()
        favorites.update(from: catalog.stations)
        player.update(from: catalog.stations)
        #if DEBUG
        DebugHooks.run(self)
        #endif
        await catalog.refreshIfStale()
        favorites.update(from: catalog.stations)
        player.update(from: catalog.stations)
    }
}

#if DEBUG
/// Voor de rooktest in CI: `-autoplay <zender-id>` start meteen een zender.
enum DebugHooks {
    @MainActor private static var hasRun = false

    @MainActor static func run(_ services: Services) {
        guard !hasRun else { return }
        hasRun = true
        print("ROOKTEST zenders=\(services.catalog.stations.count)")
        if UserDefaults.standard.bool(forKey: "demo"), services.favorites.stations.isEmpty {
            let ids = ["vrt-stubru", "vrt-mnmhits", "dpg-joe", "vrt-vuurland", "rtbf-classic21", "vrt-radio1"]
            ids.compactMap { id in services.catalog.stations.first { $0.id == id } }.forEach(services.favorites.toggle)
        }
        guard let id = UserDefaults.standard.string(forKey: "autoplay"),
              let station = services.catalog.stations.first(where: { $0.id == id }) else { return }
        services.player.play(station, in: services.catalog.featured)
        Task {
            for _ in 0..<40 {
                try? await Task.sleep(for: .seconds(1))
                let player = services.player
                print("ROOKTEST staat=\(player.state) titel=\(player.track?.title ?? "-")")
            }
        }
    }
}
#endif
