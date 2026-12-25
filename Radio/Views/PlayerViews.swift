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
                ScrollView {
                    VStack(spacing: 0) {
                        // Net geen volledig scherm: de titel van de lijst piept eronder uit.
                        content(station, side: side)
                            .frame(minHeight: geometry.size.height - 64)
                        PreviousTracks(entries: player.previousTracks)
                    }
                }
                .scrollIndicators(.hidden)
                #if DEBUG
                .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "onderaan") ? .bottom : nil)
                #endif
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
                Text(detail).font(.body).foregroundStyle(.white.opacity(0.85))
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

private struct PreviousTracks: View {
    let entries: [TrackHistory.Entry]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Eerder gespeeld")
                .font(.title3.bold())
                .frame(height: 48)
                .accessibilityAddTraits(.isHeader)
            if entries.isEmpty {
                Text("Nummers verschijnen hier terwijl je luistert, als de zender titels meestuurt.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
            }
            ForEach(entries, id: \.self) { entry in
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.track.title).font(.body.weight(.semibold))
                        Text(entry.track.artist ?? "").font(.subheadline).foregroundStyle(.white.opacity(0.85))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(entry.date, format: .dateTime.hour().minute())
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.85))
                }
                .padding(.vertical, 10)
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
        .padding(.bottom, 32)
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

/// Rustig verloop in de hoofdkleur van het logo, donker genoeg voor witte tekst.
private struct Backdrop: View {
    let station: Station
    @State private var accent: Accent?

    var body: some View {
        ZStack {
            Color.black
            if let accent {
                LinearGradient(stops: [.init(color: color(accent, 0.28), location: 0),
                                       .init(color: color(accent, 0.13), location: 0.55),
                                       .init(color: color(accent, 0.04), location: 1)], startPoint: .top, endPoint: .bottom)
                    .id(accent)
                    .transition(.opacity)
            }
        }
        .task(id: station.id) {
            let logo = await StationArtwork.logo(for: station)
            guard !Task.isCancelled else { return }
            let image = logo ?? StationArtwork.tile(for: station, side: 40)
            withAnimation(.easeInOut(duration: 0.5)) { accent = StationArtwork.accent(of: image) }
        }
    }

    private func color(_ accent: Accent, _ limit: Double) -> Color {
        let shade = accent.darkened(to: limit)
        return Color(red: shade.red, green: shade.green, blue: shade.blue)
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
