import Foundation

/// Nummers die voorbijkwamen terwijl je luisterde, per zender, nieuwste eerst.
public struct TrackHistory: Codable, Sendable {
    public struct Entry: Codable, Hashable, Sendable {
        public let track: TrackInfo
        public let date: Date
    }

    static let maximumAge: TimeInterval = 24 * 3600
    static let maximumCount = 50

    private var entries: [String: [Entry]] = [:]

    public init() {}

    /// Alleen titels met een artiest: zonder is het meestal een slogan of programmanaam.
    /// Geeft terug of er iets bijkwam.
    @discardableResult
    public mutating func add(_ track: TrackInfo, for stationID: String, at date: Date = .now) -> Bool {
        let list = entries[stationID] ?? []
        // Zenders wisselen titel en slogan af, en na herverbinden komt hetzelfde nummer opnieuw binnen.
        guard track.artist != nil, list.first?.track != track else { return false }
        entries[stationID] = Array(([Entry(track: track, date: date)] + list).prefix(Self.maximumCount))
        entries = entries.compactMapValues { list in
            let recent = list.filter { date.timeIntervalSince($0.date) < Self.maximumAge }
            return recent.isEmpty ? nil : recent
        }
        return true
    }

    /// Zonder het nummer dat nu speelt.
    public func previous(for stationID: String, current: TrackInfo?, now: Date = .now) -> [Entry] {
        let list = (entries[stationID] ?? []).filter { now.timeIntervalSince($0.date) < Self.maximumAge }
        return current != nil && list.first?.track == current ? Array(list.dropFirst()) : list
    }
}
