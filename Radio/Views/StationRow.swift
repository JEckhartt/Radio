import RadioCore
import SwiftUI

struct StationRow: View {
    let station: Station
    let queue: [Station]
    @Environment(RadioPlayer.self) private var player
    @Environment(FavoritesStore.self) private var favorites

    var body: some View {
        let isCurrent = player.station?.id == station.id && player.state != .stopped
        let isFavorite = favorites.contains(station)

        HStack(spacing: 12) {
            Button { player.play(station, in: queue) } label: {
                HStack(spacing: 12) {
                    StationTile(station: station, side: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(station.name)
                            .font(.body.weight(isCurrent ? .semibold : .regular))
                            .lineLimit(1)
                        Text(station.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if isCurrent { PlaybackIndicator(state: player.state) }
                }
                .contentShape(.rect)
            }
            .accessibilityAddTraits(isCurrent ? .isSelected : [])

            Button { favorites.toggle(station) } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .foregroundStyle(isFavorite ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(isFavorite ? "Verwijder \(station.name) uit favorieten" : "Voeg \(station.name) toe aan favorieten")
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isFavorite)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 6))
    }
}

struct PlaybackIndicator: View {
    let state: RadioPlayer.State

    var body: some View {
        switch state {
        case .connecting:
            ProgressView().accessibilityLabel("Verbinden")
        case .playing:
            Image(systemName: "waveform")
                .symbolEffect(.variableColor.iterative)
                .foregroundStyle(.tint)
                .accessibilityLabel("Speelt nu")
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.secondary)
                .accessibilityLabel("Niet bereikbaar")
        case .stopped:
            EmptyView()
        }
    }
}
