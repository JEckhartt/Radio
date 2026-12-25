import Foundation

/// Wat er nu op antenne is, uit de titel die de stream meestuurt.
public struct TrackInfo: Codable, Hashable, Sendable {
    public let artist: String?
    public let title: String

    /// Geeft nil bij reclamemarkeringen en als de zender enkel zijn eigen naam uitzendt.
    public init?(streamTitle raw: String, station: Station) {
        // BRF zet het programma ervoor: "Schlagermatinee :: Boney M. - Rasputin".
        let raw = raw.components(separatedBy: " :: ").last ?? raw
        let text = raw.trimmed.trimmingCharacters(in: CharacterSet(charactersIn: "-–")).trimmed
        guard !text.isEmpty else { return nil }

        let lower = text.lowercased()
        if lower == "ad" || lower == "unknown" || lower.hasPrefix("adbreak") || lower.hasPrefix("ad|") || lower.hasPrefix("adinject") || lower.hasPrefix("pub - ") || lower.hasPrefix("http") { return nil }

        if let range = text.range(of: " - ") {
            let artist = String(text[..<range.lowerBound]).trimmed
            let title = String(text[range.upperBound...]).trimmed
            // "MNM hits - de grootste hits, non-stop" en "UNTZ - The party never stops" zijn slogans, geen liedjes.
            if !artist.words.isEmpty, Set(artist.words).isSubset(of: station.name.words) { return nil }
            if !artist.isEmpty, !title.isEmpty {
                self.artist = artist
                self.title = title
                return
            }
        }

        let filler: Set<String> = ["vrt", "rtbf", "radio", "fm", "in", "live", "de", "la", "le"]
        let known = Set((station.name + " " + (station.network ?? "")).words).union(filler)
        if text.words.allSatisfy(known.contains) || text.squashed == station.name.squashed { return nil }
        artist = nil
        title = text
    }
}
