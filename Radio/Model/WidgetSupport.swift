import RadioCore
import SwiftUI
import WidgetKit

/// Houdt de widget op de hoogte, en alleen als er voor hem iets verandert.
@MainActor
final class WidgetUpdater {
    private var last: PlaybackSnapshot?
    private var hasWritten = false

    func update(station: Station?, track: TrackInfo?, isPlaying: Bool) {
        let snapshot = isPlaying ? station.map { PlaybackSnapshot(station: $0, track: track) } : nil
        guard !hasWritten || snapshot != last else { return }
        hasWritten = true
        last = snapshot
        WidgetLink.write(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Bediening vanuit de widget; de app kan daarvoor net op de achtergrond gestart zijn.
extension Services {
    func play(_ stationID: String, in list: [String]) async {
        await catalog.load()
        let stations = list.compactMap(find)
        guard let station = find(stationID) else { return }
        player.play(station, in: stations)
        await waitForSound()
    }

    func skip(_ step: Int, in list: [String]) async {
        guard !list.isEmpty else { return }
        let current = list.firstIndex { $0 == player.station?.id }
        let next = current.map { ($0 + step + list.count) % list.count } ?? (step > 0 ? 0 : list.count - 1)
        await play(list[next], in: list)
    }

    private func find(_ id: String) -> Station? { catalog.stations.first { $0.id == id } }

    /// iOS mag de app pas loslaten als er geluid is, anders zet het haar meteen weer stil.
    private func waitForSound() async {
        for _ in 0..<50 where player.state == .connecting { try? await Task.sleep(for: .milliseconds(200)) }
    }
}

#if DEBUG
/// Toont de widgets in de app zelf, want de simulator kan ze niet vanaf de opdrachtregel plaatsen.
struct WidgetPreview: View {
    @State private var content = WidgetContent(ids: WidgetContent.defaultIDs)

    var body: some View {
        VStack(spacing: 30) {
            widget(content, isSmall: false)
            widget(small, isSmall: true)
            widget(content, isSmall: false).environment(\.widgetRenderingMode, .accented)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.gray)
        .task {
            while !Task.isCancelled {
                content = await WidgetContent.load(ids: WidgetContent.defaultIDs)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var small: WidgetContent {
        var result = content
        result.stations = Array(content.stations.prefix(1))
        return result
    }

    private func widget(_ content: WidgetContent, isSmall: Bool) -> some View {
        RadioWidgetView(content: content, isSmall: isSmall)
            .padding(16)
            .frame(width: isSmall ? 158 : 338, height: 158)
            .background { RadioWidgetBackground(content: content) }
            .clipShape(.rect(cornerRadius: 24, style: .continuous))
    }
}

/// Doorloopt de knoppen van de widget zoals iOS dat doet.
enum WidgetTest {
    @MainActor static func run() async {
        let list = WidgetContent.defaultIDs
        func report(_ step: String) {
            let read = WidgetLink.read()
            print("WIDGETTEST \(step) speler=\(Services.shared.player.state) \(Services.shared.player.station?.id ?? "-") widget=\(read?.stationID ?? "leeg") titel=\(read?.title ?? "-")")
        }
        report("start")
        _ = try? await PlayStationIntent(stationID: "dpg-willy", list: list).perform()
        report("speel")
        _ = try? await SkipStationIntent(step: -1, list: list).perform()
        try? await Task.sleep(for: .seconds(4))
        report("vorige")
        _ = try? await PauseRadioIntent().perform()
        report("pauze")
        try? await Task.sleep(for: .seconds(12))
        _ = try? await PlayStationIntent(stationID: "dpg-qmusic", list: list).perform()
        try? await Task.sleep(for: .seconds(4))
        report("opnieuw")
    }
}
#endif
