import Foundation
import Observation
import RadioCore

@MainActor @Observable
final class CatalogStore {
    private(set) var stations: [Station] = []

    var featured: [Station] { stations.filter(\.isFeatured) }
    var community: [Station] { stations.filter { !$0.isFeatured } }

    @ObservationIgnored private var loading: Task<[Station], Never>?
    @ObservationIgnored private var isRefreshing = false

    private nonisolated static let maxAge: TimeInterval = 24 * 60 * 60
    private nonisolated static let cacheFile = URL.applicationSupportDirectory.appending(path: "zenders.json")

    /// Toont meteen wat we al hebben: de laatst opgehaalde lijst, of de meegeleverde.
    func load() async {
        guard stations.isEmpty else { return }
        let task = loading ?? Task.detached(priority: .userInitiated) { Self.readLocal() }
        loading = task
        let result = await task.value
        if stations.isEmpty { stations = result }
    }

    func refreshIfStale() async {
        guard !stations.isEmpty, Self.cacheAge > Self.maxAge else { return }
        await refresh()
    }

    /// Mislukt het ophalen, dan blijft de huidige lijst gewoon staan.
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        // Losse taak: loslaten van pull-to-refresh mag het ophalen niet afbreken.
        let fresh = await Task.detached { () -> [Station]? in
            guard let data = try? await RadioBrowserClient().fetchBelgium(),
                  let raw = try? RawStation.decodeList(data),
                  let builder = try? CatalogBuilder() else { return nil }
            try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
            try? data.write(to: Self.cacheFile, options: .atomic)
            return builder.build(from: raw)
        }.value
        if let fresh { stations = fresh }
    }

    private nonisolated static var cacheAge: TimeInterval {
        let values = try? cacheFile.resourceValues(forKeys: [.contentModificationDateKey])
        return values?.contentModificationDate.map { -$0.timeIntervalSinceNow } ?? .infinity
    }

    private nonisolated static func readLocal() -> [Station] {
        guard let builder = try? CatalogBuilder() else { return [] }
        let cached = (try? Data(contentsOf: cacheFile)).flatMap { try? RawStation.decodeList($0) }
        return builder.build(from: cached ?? (try? CatalogBuilder.bundledSnapshot()) ?? [])
    }
}
