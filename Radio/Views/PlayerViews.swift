import AVKit
import RadioCore
import SwiftUI

extension RadioPlayer {
    /// Eén regel over wat er gebeurt of speelt.
    var statusLine: String {
        switch state {
        case .connecting: return "Verbinden…"
        case .failed: return "Zender niet bereikbaar"
        case .playing:
            guard let track else { return "Live" }
            return [track.artist, track.title].compactMap { $0 }.joined(separator: " – ")
        case .stopped: return "Gepauzeerd"
        }
    }
}

struct MiniPlayer: View {
    let open: () -> Void
    @Environment(RadioPlayer.self) private var player

    var body: some View {
        if let station = player.station {
            HStack(spacing: 12) {
                Button(action: open) {
                    HStack(spacing: 12) {
                        StationTile(station: station, side: 40)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(station.name).font(.subheadline.weight(.semibold))
                            Text(player.statusLine).font(.caption).foregroundStyle(.secondary)
                        }
                        .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .accessibilityHint("Opent de speler")

                Button(action: player.toggle) {
                    Image(systemName: player.isActive ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel(player.isActive ? "Pauzeer" : "Speel af")
            }
            .buttonStyle(.plain)
            .padding(.leading, 10)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: .rect(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
    }
}

struct PlayerView: View {
    @Environment(RadioPlayer.self) private var player
    @Environment(FavoritesStore.self) private var favorites

    var body: some View {
        if let station = player.station {
            ViewThatFits(in: .vertical) {
                content(station, tile: 260)
                content(station, tile: 140)
                ScrollView { content(station, tile: 140) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(station.tint.opacity(0.18).gradient)
            .presentationDragIndicator(.visible)
        }
    }

    private func content(_ station: Station, tile: CGFloat) -> some View {
        VStack(spacing: 28) {
            StationTile(station: station, side: tile)
                .shadow(color: .black.opacity(0.2), radius: 20, y: 10)

            VStack(spacing: 6) {
                Text(station.name).font(.title2.bold())
                Text(station.subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            nowOnAir.frame(minHeight: 56)

            HStack(spacing: 36) {
                skipButton("backward.fill", "Vorige zender", -1)
                Button(action: player.toggle) {
                    Image(systemName: player.isActive ? "pause.fill" : "play.fill")
                        .font(.system(size: 34))
                        .contentTransition(.symbolEffect(.replace))
                        .foregroundStyle(Color(.systemBackground))
                        .frame(width: 80, height: 80)
                        .background(.primary, in: .circle)
                }
                .accessibilityLabel(player.isActive ? "Pauzeer" : "Speel af")
                skipButton("forward.fill", "Volgende zender", 1)
            }

            HStack(spacing: 48) {
                let isFavorite = favorites.contains(station)
                Button { favorites.toggle(station) } label: {
                    Image(systemName: isFavorite ? "heart.fill" : "heart")
                        .font(.title2)
                        .foregroundStyle(isFavorite ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(isFavorite ? "Verwijder uit favorieten" : "Voeg toe aan favorieten")
                RoutePicker().frame(width: 44, height: 44)
            }
        }
        .buttonStyle(.plain)
        .padding(24)
    }

    @ViewBuilder
    private var nowOnAir: some View {
        if player.state == .playing, let track = player.track {
            VStack(spacing: 2) {
                Text(track.title).font(.headline)
                if let artist = track.artist { Text(artist).foregroundStyle(.secondary) }
            }
            .lineLimit(2)
            .multilineTextAlignment(.center)
        } else {
            Text(player.statusLine).foregroundStyle(.secondary)
        }
    }

    private func skipButton(_ symbol: String, _ label: String, _ step: Int) -> some View {
        Button { player.skip(step) } label: {
            Image(systemName: symbol).font(.title2).frame(width: 52, height: 52).contentShape(.rect)
        }
        .disabled(!player.canSkip)
        .opacity(player.canSkip ? 1 : 0.3)
        .accessibilityLabel(label)
    }
}

/// AirPlay en bluetooth.
private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .label
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}
