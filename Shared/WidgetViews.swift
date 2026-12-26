import AppIntents
import RadioCore
import SwiftUI
import WidgetKit

/// Alles wat de widget toont, vooraf geladen: een widget kan zelf niets meer ophalen.
struct WidgetContent {
    struct Playing {
        let snapshot: PlaybackSnapshot
        let station: Station
        let logo: UIImage?
        let accent: Accent
    }

    static let defaultIDs = ["vrt-stubru", "dpg-qmusic", "dpg-willy", "vrt-vuurland"]

    static let catalog: [String: Station] = {
        guard let builder = try? CatalogBuilder() else { return [:] }
        let stations = builder.build(from: (try? CatalogBuilder.bundledSnapshot()) ?? [])
        return Dictionary(stations.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }()

    var stations: [Station]
    var logos: [String: UIImage] = [:]
    var playing: Playing?

    /// Nog zonder logo's, voor de voorvertoning.
    init(ids: [String]) { stations = ids.compactMap { Self.catalog[$0] } }

    @MainActor static func load(ids: [String]) async -> WidgetContent {
        var content = WidgetContent(ids: ids)
        if let snapshot = WidgetLink.read() {
            let station = catalog[snapshot.stationID] ?? Station(id: snapshot.stationID, name: snapshot.stationName, streams: [])
            let logo = await loadLogo(station)
            content.playing = Playing(snapshot: snapshot, station: station, logo: logo,
                                      accent: StationArtwork.accent(of: logo ?? StationArtwork.tile(for: station, side: 40)))
            return content
        }
        await withTaskGroup(of: (String, UIImage?).self) { group in
            for station in content.stations { group.addTask { (station.id, await loadLogo(station)) } }
            for await (id, logo) in group { content.logos[id] = logo }
        }
        return content
    }

    /// Klein houden: iOS weigert widgets met te grote afbeeldingen.
    @MainActor private static func loadLogo(_ station: Station) async -> UIImage? {
        await StationArtwork.logo(for: station).map { StationArtwork.framed($0, side: 300) }
    }
}

struct RadioWidgetView: View {
    let content: WidgetContent
    let isSmall: Bool
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var ids: [String] { content.stations.map(\.id) }

    var body: some View {
        if let playing = content.playing {
            Group { if isSmall { smallPlayer(playing) } else { mediumPlayer(playing) } }
                .foregroundStyle(.white)
                .buttonStyle(.plain)
        } else {
            HStack(alignment: .top, spacing: 14) {
                ForEach(content.stations) { station in
                    Button(intent: PlayStationIntent(stationID: station.id, list: ids)) {
                        VStack(spacing: 8) {
                            WidgetCover(station: station, logo: content.logos[station.id])
                            Text(station.shortName)
                                .font(isSmall ? .footnote.weight(.semibold) : .caption.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .lineLimit(isSmall ? 1 : 2)
                                .minimumScaleFactor(0.8)
                        }
                        .contentShape(.rect)
                    }
                    .accessibilityLabel("Speel \(station.name)")
                }
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func mediumPlayer(_ playing: WidgetContent.Playing) -> some View {
        HStack(spacing: 16) {
            WidgetCover(station: playing.station, logo: playing.logo)
            VStack(alignment: .leading, spacing: 0) {
                Text(playing.snapshot.title ?? playing.station.name).font(.headline)
                Group {
                    if let artist = playing.snapshot.artist { Text(artist) }
                    Text(playing.snapshot.title == nil ? playing.station.subtitle : playing.station.name)
                }
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
                Spacer(minLength: 4)
                HStack {
                    skipButton("backward.fill", "Vorige zender", -1)
                    Spacer()
                    pauseButton
                    Spacer()
                    skipButton("forward.fill", "Volgende zender", 1)
                }
            }
            .lineLimit(1)
        }
    }

    private func smallPlayer(_ playing: WidgetContent.Playing) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                WidgetCover(station: playing.station, logo: playing.logo).frame(width: 52, height: 52)
                Spacer()
                pauseButton
            }
            Spacer(minLength: 8)
            Text(playing.snapshot.title ?? playing.station.name).font(.subheadline.weight(.semibold)).lineLimit(2)
            Text(playing.snapshot.artist ?? playing.station.subtitle)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
        }
    }

    private var pauseButton: some View {
        Button(intent: PauseRadioIntent()) {
            if renderingMode == .fullColor {
                Image(systemName: "pause.fill")
                    .font(.title3)
                    .foregroundStyle(.black)
                    .frame(width: 44, height: 44)
                    .background(.white, in: .circle)
            } else {
                // Een getint of doorzichtig beginscherm maakt alles wit; hier is het teken uit de cirkel gesneden.
                Image(systemName: "pause.circle.fill").resizable().frame(width: 44, height: 44)
            }
        }
        .accessibilityLabel("Pauzeer")
    }

    private func skipButton(_ symbol: String, _ label: String, _ step: Int) -> some View {
        Button(intent: SkipStationIntent(step: step, list: ids)) {
            Image(systemName: symbol).font(.title3).frame(width: 44, height: 44).contentShape(.rect)
        }
        .accessibilityLabel(label)
    }
}

struct RadioWidgetBackground: View {
    let content: WidgetContent

    var body: some View {
        if let playing = content.playing { playing.accent.gradient } else { Color(.systemBackground) }
    }
}

private struct WidgetCover: View {
    let station: Station
    let logo: UIImage?

    var body: some View {
        Group {
            if let logo { fullColor(Image(uiImage: logo).resizable()) } else { MonogramTile(station: station) }
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: 11, style: .continuous))
        .accessibilityHidden(true)
    }

    /// Anders maakt een getint beginscherm van elk logo een wit vlak.
    @ViewBuilder private func fullColor(_ image: Image) -> some View {
        if #available(iOS 18.0, *) { image.widgetAccentedRenderingMode(.fullColor) } else { image }
    }
}
