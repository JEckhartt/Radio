import AVKit
import RadioCore
import SwiftUI
import UIKit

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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let station = player.station {
            GeometryReader { geometry in
                let side = min(geometry.size.width - 56, geometry.size.height * 0.46)
                ViewThatFits(in: .vertical) {
                    content(station, side: side)
                    ScrollView { content(station, side: side * 0.7) }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .background { Backdrop(station: station).ignoresSafeArea() }
            .environment(\.colorScheme, .dark)
            .presentationDragIndicator(.visible)
            .presentationBackground(.black)
        }
    }

    private func content(_ station: Station, side: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            StationTile(station: station, side: side)
                .shadow(color: .black.opacity(0.35), radius: 28, y: 16)
                .scaleEffect(player.isActive || reduceMotion ? 1 : 0.86)
                .animation(.spring(duration: 0.45, bounce: 0.25), value: player.isActive)
            Spacer(minLength: 28)
            titles(station)
            Spacer(minLength: 24)
            controls
            Spacer(minLength: 24)
            HStack {
                LiveBadge(state: player.state)
                Spacer()
                RoutePicker().frame(width: 44, height: 44)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.bottom, 12)
    }

    /// Het nummer als we het kennen, anders de zender.
    private func titles(_ station: Station) -> some View {
        let track = player.state == .playing ? player.track : nil
        let detail = track.map { [$0.artist, station.name].compactMap { $0 }.joined(separator: " · ") } ?? station.subtitle
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(track?.title ?? station.name).font(.title2.bold())
                Text(detail).font(.body).foregroundStyle(.white.opacity(0.75))
            }
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            HeartButton(station: station)
        }
    }

    private var controls: some View {
        HStack {
            skipButton("backward.fill", "Vorige zender", -1)
            Spacer()
            Button(action: player.toggle) {
                Image(systemName: player.isActive ? "pause.fill" : "play.fill")
                    .font(.system(size: 34))
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(.black)
                    .frame(width: 80, height: 80)
                    .background(.white, in: .circle)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(player.isActive ? "Pauzeer" : "Speel af")
            Spacer()
            skipButton("forward.fill", "Volgende zender", 1)
        }
        .padding(.horizontal, 20)
    }

    private func skipButton(_ symbol: String, _ label: String, _ step: Int) -> some View {
        Button { player.skip(step) } label: {
            Image(systemName: symbol).font(.title).frame(width: 60, height: 60).contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .disabled(!player.canSkip)
        .opacity(player.canSkip ? 1 : 0.3)
        .accessibilityLabel(label)
    }
}

private struct HeartButton: View {
    let station: Station
    @Environment(FavoritesStore.self) private var favorites

    var body: some View {
        let isFavorite = favorites.contains(station)
        Button { favorites.toggle(station) } label: {
            Image(systemName: isFavorite ? "heart.fill" : "heart")
                .font(.title2)
                .symbolEffect(.bounce, value: isFavorite)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .sensoryFeedback(.selection, trigger: isFavorite)
        .accessibilityLabel(isFavorite ? "Verwijder uit favorieten" : "Voeg toe aan favorieten")
    }
}

private struct LiveBadge: View {
    let state: RadioPlayer.State

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(state == .playing ? Color(red: 1, green: 0.27, blue: 0.27) : .white.opacity(0.5)).frame(width: 8, height: 8)
            Text(label).font(.subheadline.weight(.medium))
        }
        .accessibilityElement(children: .combine)
    }

    private var label: String {
        switch state {
        case .playing: "Live"
        case .connecting: "Verbinden…"
        case .failed: "Zender niet bereikbaar"
        case .stopped: "Gepauzeerd"
        }
    }
}

/// De kleuren van het logo, sterk vervaagd en verdonkerd zodat witte tekst altijd leesbaar blijft.
private struct Backdrop: View {
    let station: Station
    @State private var logo: UIImage?

    var body: some View {
        ZStack {
            station.tint
            if let logo {
                GeometryReader { geometry in
                    Image(uiImage: logo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .scaleEffect(1.5)
                        .blur(radius: 70, opaque: true)
                }
                .transition(.opacity)
            }
            LinearGradient(colors: [.black.opacity(0.45), .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
        }
        .clipped()
        .task(id: station.id) {
            let new = await StationArtwork.logo(for: station)
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.5)) { logo = new }
        }
    }
}

/// AirPlay en bluetooth.
private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}
