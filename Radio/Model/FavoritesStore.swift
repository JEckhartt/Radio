import Foundation
import Observation
import RadioCore
import SwiftUI

/// Bewaart volledige zenders, zodat een favoriet blijft werken als hij uit de database verdwijnt.
@MainActor @Observable
final class FavoritesStore {
    private(set) var stations: [Station] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(stations), forKey: Self.key) }
    }

    private static let key = "favorieten"

    init() {
        let data = UserDefaults.standard.data(forKey: Self.key)
        stations = data.flatMap { try? JSONDecoder().decode([Station].self, from: $0) } ?? []
    }

    func contains(_ station: Station) -> Bool { stations.contains { $0.id == station.id } }

    func toggle(_ station: Station) {
        if contains(station) {
            stations.removeAll { $0.id == station.id }
        } else {
            stations.append(station)
        }
    }

    func remove(at offsets: IndexSet) { stations.remove(atOffsets: offsets) }

    func move(from source: IndexSet, to destination: Int) {
        stations.move(fromOffsets: source, toOffset: destination)
    }

    /// Neemt gewijzigde streams over uit een verse catalogus.
    func update(from catalog: [Station]) {
        let byID = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let updated = stations.map { byID[$0.id] ?? $0 }
        if updated != stations { stations = updated }
    }
}
