import RadioCore
import SwiftUI

struct RootView: View {
    @AppStorage("tabblad") private var tab = "zenders"
    @State private var showsPlayer = false

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .miniPlayer { showsPlayer = true }
                .tabItem { Label("Luister", systemImage: "play.circle.fill") }
                .tag("zenders")
            SearchView()
                .miniPlayer { showsPlayer = true }
                .tabItem { Label("Zoek", systemImage: "magnifyingglass") }
                .tag("zoek")
            FavoritesView(browse: { tab = "zenders" })
                .miniPlayer { showsPlayer = true }
                .tabItem { Label("Favorieten", systemImage: "heart.fill") }
                .tag("favorieten")
        }
        .sheet(isPresented: $showsPlayer) { PlayerView() }
        .tint(.brand)
        #if DEBUG
        .task { if UserDefaults.standard.bool(forKey: "speler") { showsPlayer = true } }
        .overlay { if UserDefaults.standard.bool(forKey: "widget") { WidgetPreview().task { await WidgetTest.run() } } }
        #endif
    }
}

extension Color {
    /// Expliciet in code: met enkel de AccentColor-asset bleef het gekozen tabblad op iOS 26 onzichtbaar.
    static let brand = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.353, blue: 0.373, alpha: 1)
            : UIColor(red: 0.784, green: 0.063, blue: 0.18, alpha: 1)
    })
}

private extension View {
    func miniPlayer(open: @escaping () -> Void) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayer(open: open) }
    }
}
