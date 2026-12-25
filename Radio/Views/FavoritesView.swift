import SwiftUI

struct FavoritesView: View {
    let browse: () -> Void
    @Environment(FavoritesStore.self) private var favorites
    @State private var isEditing = false

    var body: some View {
        NavigationStack {
            Group {
                if favorites.stations.isEmpty {
                    ContentUnavailableView {
                        Label("Nog geen favorieten", systemImage: "heart")
                    } description: {
                        Text("Tik op het hartje in de speler, of houd een zender ingedrukt.")
                    } actions: {
                        Button("Ontdek zenders", action: browse)
                    }
                } else if isEditing {
                    list
                } else {
                    grid
                }
            }
            .navigationTitle("Favorieten")
            .toolbar {
                if !favorites.stations.isEmpty {
                    Button(isEditing ? "Gereed" : "Wijzig") { withAnimation { isEditing.toggle() } }
                }
            }
            .onChange(of: favorites.stations.isEmpty) { _, isEmpty in if isEmpty { isEditing = false } }
        }
    }

    private var grid: some View {
        GeometryReader { geometry in
            let side = max(100, (geometry.size.width - 56) / 2)
            ScrollView {
                LazyVGrid(columns: [GridItem(.fixed(side), spacing: 16), GridItem(.fixed(side))], spacing: 22) {
                    ForEach(favorites.stations) { StationCard(station: $0, queue: favorites.stations, side: side) }
                }
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var list: some View {
        List {
            ForEach(favorites.stations) { station in
                HStack(spacing: 12) {
                    StationTile(station: station, side: 44)
                    Text(station.name)
                }
            }
            .onDelete(perform: favorites.remove)
            .onMove(perform: favorites.move)
        }
        .listStyle(.plain)
        .environment(\.editMode, .constant(.active))
    }
}
