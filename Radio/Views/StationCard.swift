import RadioCore
import SwiftUI

/// Cover met naam eronder, zoals een album in een muziekapp.
struct StationCard: View {
    let station: Station
    let queue: [Station]
    let side: CGFloat
    @Environment(RadioPlayer.self) private var player

    var body: some View {
        let isCurrent = player.station?.id == station.id && player.state != .stopped
        Button { player.play(station, in: queue) } label: {
            VStack(alignment: .leading, spacing: 8) {
                StationTile(station: station, side: side)
                    .overlay(alignment: .bottomTrailing) {
                        if isCurrent {
                            PlaybackIndicator(state: player.state)
                                .font(.subheadline.bold())
                                .frame(width: 34, height: 34)
                                .background(.regularMaterial, in: .circle)
                                .padding(8)
                        }
                    }
                VStack(alignment: .leading, spacing: 1) {
                    Text(station.shortName).font(.subheadline.weight(.semibold))
                    Text(station.genres.first?.label ?? station.subtitle).font(.footnote).foregroundStyle(.secondary)
                }
                .lineLimit(1)
            }
            .frame(width: side, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(station.name)
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
        .contextMenu { FavoriteButton(station: station) }
    }
}

struct FavoriteButton: View {
    let station: Station
    @Environment(FavoritesStore.self) private var favorites

    var body: some View {
        let isFavorite = favorites.contains(station)
        Button(isFavorite ? "Verwijder uit favorieten" : "Voeg toe aan favorieten",
               systemImage: isFavorite ? "heart.slash" : "heart") { favorites.toggle(station) }
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
