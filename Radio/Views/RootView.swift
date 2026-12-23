import RadioCore
import SwiftUI

struct RootView: View {
    @AppStorage("tabblad") private var tab = "zenders"
    @State private var showsPlayer = false

    var body: some View {
        TabView(selection: $tab) {
            StationsView()
                .miniPlayer { showsPlayer = true }
                .tabItem { Label("Zenders", systemImage: "antenna.radiowaves.left.and.right") }
                .tag("zenders")
            FavoritesView(browse: { tab = "zenders" })
                .miniPlayer { showsPlayer = true }
                .tabItem { Label("Favorieten", systemImage: "heart.fill") }
                .tag("favorieten")
        }
        .sheet(isPresented: $showsPlayer) { PlayerView() }
    }
}

private extension View {
    func miniPlayer(open: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayer(open: open) }
    }
}
