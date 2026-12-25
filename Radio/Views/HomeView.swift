import RadioCore
import SwiftUI

struct HomeView: View {
    @Environment(CatalogStore.self) private var catalog
    @Environment(FavoritesStore.self) private var favorites
    @Environment(RadioPlayer.self) private var player

    var body: some View {
        let byID = Dictionary(catalog.featured.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 30) {
                    if !favorites.stations.isEmpty { QuickPicks(stations: favorites.stations) }
                    if player.recents.count > 1 {
                        ShelfRow(title: "Onlangs beluisterd", stations: player.recents, side: 116)
                    }
                    ForEach(Array(Shelf.home.enumerated()), id: \.element.id) { index, shelf in
                        let stations = shelf.stations(in: byID)
                        if !stations.isEmpty {
                            ShelfRow(title: shelf.title, stations: stations, side: index == 0 ? 196 : 148)
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .overlay { if catalog.stations.isEmpty { ProgressView() } }
            .refreshable { await catalog.refresh() }
            .navigationTitle("Luister")
        }
    }
}

private struct ShelfRow: View {
    let title: String
    let stations: [Station]
    let side: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title2.bold())
                .padding(.horizontal, 16)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(stations) { StationCard(station: $0, queue: stations, side: side) }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
        }
    }
}

/// Je eerste zes favorieten, met één tik bereikbaar.
private struct QuickPicks: View {
    let stations: [Station]
    @Environment(RadioPlayer.self) private var player

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
            ForEach(stations.prefix(6)) { station in
                let isCurrent = player.station?.id == station.id && player.state != .stopped
                Button { player.play(station, in: stations) } label: {
                    HStack(spacing: 10) {
                        StationTile(station: station, side: 44)
                        Text(station.shortName)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        if isCurrent { PlaybackIndicator(state: player.state).font(.footnote) }
                    }
                    .padding(6)
                    .padding(.trailing, 4)
                    .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14, style: .continuous))
                    .contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .contextMenu { FavoriteButton(station: station) }
            }
        }
        .padding(.horizontal, 16)
    }
}
