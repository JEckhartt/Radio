import RadioCore
import SwiftUI

struct SearchView: View {
    @Environment(CatalogStore.self) private var catalog
    @State private var query = ""

    var body: some View {
        let filter = StationFilter(query: query)
        NavigationStack {
            Group {
                if filter.isActive {
                    StationList(stations: filter.apply(to: catalog.stations))
                } else {
                    browse
                }
            }
            .navigationTitle("Zoek")
            .navigationDestination(for: Category.self) { CategoryView(category: $0) }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Zender of omroep")
            .autocorrectionDisabled()
        }
    }

    private var browse: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
                ForEach(Category.all) { category in
                    NavigationLink(value: category) {
                        CategoryCard(category: category, cover: catalog.stations.first { $0.id == category.coverID })
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
    }
}

struct Category: Identifiable, Hashable {
    let title: String
    let genre: Genre?
    let color: Color
    let coverID: String
    var id: String { title }

    static let all: [Category] = [
        Category(title: "Alle zenders", genre: nil, color: Color(red: 0.13, green: 0.14, blue: 0.17), coverID: "vrt-radio1"),
        genre(.hits, 0.83, 0.10, 0.42, "vrt-mnm"),
        genre(.rock, 0.42, 0.16, 0.62, "vrt-stubru"),
        genre(.dance, 0.10, 0.30, 0.82, "vrt-untz"),
        genre(.oldies, 0.80, 0.33, 0.05, "dpg-joegold"),
        Category(title: "Nederlandstalig", genre: .local, color: Color(red: 0.05, green: 0.47, blue: 0.40), coverID: "dpg-joell"),
        genre(.classical, 0.38, 0.34, 0.66, "vrt-klara"),
        genre(.jazz, 0.55, 0.20, 0.22, "rtbf-musiq3"),
        genre(.news, 0.05, 0.38, 0.60, "vrt-nws"),
        genre(.urban, 0.25, 0.25, 0.29, "rtbf-tarmac"),
        genre(.chill, 0.10, 0.45, 0.56, "vrt-relax"),
    ]

    private static func genre(_ genre: Genre, _ red: Double, _ green: Double, _ blue: Double, _ cover: String) -> Category {
        Category(title: genre.label, genre: genre, color: Color(red: red, green: green, blue: blue), coverID: cover)
    }
}

private struct CategoryCard: View {
    let category: Category
    let cover: Station?

    var body: some View {
        category.color
            .frame(height: 108)
            .overlay(alignment: .bottomTrailing) {
                if let cover {
                    StationTile(station: cover, side: 72)
                        .rotationEffect(.degrees(22))
                        .shadow(color: .black.opacity(0.3), radius: 6, y: 3)
                        .offset(x: 14, y: 10)
                }
            }
            .overlay(alignment: .topLeading) {
                Text(category.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .padding(12)
            }
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
            .contentShape(.rect)
    }
}

private struct CategoryView: View {
    let category: Category
    @Environment(CatalogStore.self) private var catalog
    @State private var language: Language?

    var body: some View {
        StationList(stations: StationFilter(language: language, genre: category.genre).apply(to: catalog.stations))
            .navigationTitle(category.title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                Menu {
                    Picker("Taal", selection: $language) {
                        Text("Alle talen").tag(Language?.none)
                        ForEach(Language.allCases) { Text($0.label).tag(Language?.some($0)) }
                    }
                } label: {
                    Text(language?.label ?? "Taal")
                }
            }
    }
}

struct StationList: View {
    let stations: [Station]

    var body: some View {
        List(stations) { StationRow(station: $0, queue: stations).listRowSeparator(.hidden) }
            .listStyle(.plain)
            .overlay {
                if stations.isEmpty {
                    ContentUnavailableView("Geen zenders gevonden", systemImage: "magnifyingglass",
                                           description: Text("Probeer een andere naam of taal."))
                }
            }
    }
}
