import AppIntents
import RadioCore
import SwiftUI
import WidgetKit

@main
struct RadioWidgets: WidgetBundle {
    var body: some Widget {
        FourStationsWidget()
        OneStationWidget()
    }
}

struct FourStationsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "vier-zenders", intent: FourStationsIntent.self, provider: RadioProvider<FourStationsIntent>()) {
            RadioEntryView(entry: $0, isSmall: false)
        }
        .configurationDisplayName("Vier zenders")
        .description("Start je zenders met één tik.")
        .supportedFamilies([.systemMedium])
    }
}

struct OneStationWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "een-zender", intent: OneStationIntent.self, provider: RadioProvider<OneStationIntent>()) {
            RadioEntryView(entry: $0, isSmall: true)
        }
        .configurationDisplayName("Eén zender")
        .description("Start je zender met één tik.")
        .supportedFamilies([.systemSmall])
    }
}

private struct RadioEntryView: View {
    let entry: RadioEntry
    let isSmall: Bool

    var body: some View {
        RadioWidgetView(content: entry.content, isSmall: isSmall)
            .containerBackground(for: .widget) { RadioWidgetBackground(content: entry.content) }
    }
}

// MARK: - Gegevens

struct RadioEntry: TimelineEntry {
    let date: Date
    let content: WidgetContent
}

protocol StationChoice: WidgetConfigurationIntent {
    var chosen: [StationEntity?] { get }
}

extension StationChoice {
    /// Vult lege plaatsen aan met standaardzenders die er nog niet in staan.
    var ids: [String] {
        var spare = WidgetContent.defaultIDs.filter { id in !chosen.contains { $0?.id == id } }
        var result: [String] = []
        for station in chosen {
            if let id = station?.id, !result.contains(id) { result.append(id) } else if !spare.isEmpty { result.append(spare.removeFirst()) }
        }
        return result
    }
}

struct RadioProvider<Choice: StationChoice>: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> RadioEntry {
        RadioEntry(date: .now, content: WidgetContent(ids: Choice().ids))
    }

    func snapshot(for configuration: Choice, in context: Context) async -> RadioEntry {
        RadioEntry(date: .now, content: await WidgetContent.load(ids: configuration.ids))
    }

    func timeline(for configuration: Choice, in context: Context) async -> Timeline<RadioEntry> {
        let entry = await snapshot(for: configuration, in: context)
        // De app meldt elke wijziging zelf. Dit vangt op dat ze is afgesloten, of dat een logo niet laadde.
        let isComplete = entry.content.playing == nil && entry.content.logos.count == entry.content.stations.count
        return Timeline(entries: [entry], policy: isComplete ? .never : .after(.now + 15 * 60))
    }
}

// MARK: - Zenders kiezen

struct OneStationIntent: StationChoice {
    static let title: LocalizedStringResource = "Kies je zender"

    @Parameter(title: "Zender") var station: StationEntity?

    var chosen: [StationEntity?] { [station] }
}

struct FourStationsIntent: StationChoice {
    static let title: LocalizedStringResource = "Kies je zenders"

    @Parameter(title: "Zender 1") var first: StationEntity?
    @Parameter(title: "Zender 2") var second: StationEntity?
    @Parameter(title: "Zender 3") var third: StationEntity?
    @Parameter(title: "Zender 4") var fourth: StationEntity?

    var chosen: [StationEntity?] { [first, second, third, fourth] }
}

struct StationEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Zender"
    static let defaultQuery = StationQuery()

    let id: String
    let name: String
    let detail: String

    init(_ station: Station) {
        id = station.id
        name = station.name
        detail = station.subtitle
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(detail)")
    }
}

struct StationQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [StationEntity] {
        identifiers.compactMap { WidgetContent.catalog[$0] }.map(StationEntity.init)
    }

    func entities(matching string: String) async throws -> [StationEntity] {
        StationFilter(query: string).apply(to: Array(WidgetContent.catalog.values))
            .sorted { ($0.isFeatured ? 0 : 1, $0.name) < ($1.isFeatured ? 0 : 1, $1.name) }
            .map(StationEntity.init)
    }

    /// De grote zenders; de lokale vind je via het zoekveld.
    func suggestedEntities() async throws -> [StationEntity] {
        try CatalogBuilder().build(from: []).map(StationEntity.init)
    }
}
