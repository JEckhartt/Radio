import SwiftUI

struct FavoritesView: View {
    let browse: () -> Void
    @Environment(FavoritesStore.self) private var favorites

    var body: some View {
        NavigationStack {
            List {
                ForEach(favorites.stations) { StationRow(station: $0, queue: favorites.stations) }
                    .onDelete(perform: favorites.remove)
                    .onMove(perform: favorites.move)
            }
            .listStyle(.plain)
            .navigationTitle("Favorieten")
            .toolbar { if favorites.stations.count > 1 { EditButton() } }
            .overlay {
                if favorites.stations.isEmpty {
                    ContentUnavailableView {
                        Label("Nog geen favorieten", systemImage: "heart")
                    } description: {
                        Text("Tik op het hartje naast een zender. Je favorieten staan ook vooraan in CarPlay.")
                    } actions: {
                        Button("Bekijk zenders", action: browse)
                    }
                }
            }
        }
    }
}
