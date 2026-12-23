import RadioCore
import SwiftUI

struct StationsView: View {
    @Environment(CatalogStore.self) private var catalog
    @State private var filter = StationFilter()

    var body: some View {
        let results = filter.apply(to: catalog.stations)
        let featured = results.filter(\.isFeatured)
        let community = results.filter { !$0.isFeatured }

        NavigationStack {
            List {
                Section {
                    FilterBar(filter: $filter)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                }
                section("Grote zenders", featured, queue: results)
                section("Lokaal & online", community, queue: results)
            }
            .listStyle(.plain)
            .overlay { placeholder(isEmpty: results.isEmpty) }
            .refreshable { await catalog.refresh() }
            .navigationTitle("Zenders")
            .searchable(text: $filter.query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Zoek een zender")
            .autocorrectionDisabled()
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ stations: [Station], queue: [Station]) -> some View {
        if !stations.isEmpty {
            Section {
                ForEach(stations) { StationRow(station: $0, queue: queue) }
            } header: {
                HStack {
                    Text(title)
                    Spacer()
                    Text(stations.count, format: .number).foregroundStyle(.secondary).monospacedDigit()
                }
            }
        }
    }

    @ViewBuilder
    private func placeholder(isEmpty: Bool) -> some View {
        if catalog.stations.isEmpty {
            ProgressView()
        } else if isEmpty {
            ContentUnavailableView {
                Label("Geen zenders gevonden", systemImage: "magnifyingglass")
            } description: {
                Text("Probeer een andere naam of verruim je filters.")
            } actions: {
                Button("Wis filters") { filter = StationFilter() }
            }
        }
    }
}

private struct FilterBar: View {
    @Binding var filter: StationFilter

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    Picker("Genre", selection: $filter.genre) {
                        Text("Alle genres").tag(Genre?.none)
                        ForEach(Genre.allCases) { Text($0.label).tag(Genre?.some($0)) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(filter.genre?.label ?? "Genre")
                        Image(systemName: "chevron.down").font(.caption2.bold())
                    }
                    .chip(isOn: filter.genre != nil)
                }
                ForEach(Language.allCases) { language in
                    let isOn = filter.language == language
                    Button { filter.language = isOn ? nil : language } label: {
                        Text(language.label).chip(isOn: isOn)
                    }
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
            .padding(.vertical, 6)
        }
    }
}

private extension View {
    func chip(isOn: Bool) -> some View {
        font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .frame(minHeight: 36)
            .foregroundStyle(isOn ? Color(.systemBackground) : .primary)
            .background(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(Color(.secondarySystemFill)), in: .capsule)
            .contentShape(.capsule)
    }
}
